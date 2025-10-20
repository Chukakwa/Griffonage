;; Griffonage - Location-based AR Challenges with Token Rewards
;; A decentralized platform for creating, completing, and verifying AR challenges
;; with integrated DeFi mechanics including staking, liquidity pools, and NFT rewards

;; ============================================================================
;; Constants and Error Codes
;; ============================================================================

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_PARAMS (err u101))
(define-constant ERR_CHALLENGE_NOT_FOUND (err u102))
(define-constant ERR_CHALLENGE_EXPIRED (err u103))
(define-constant ERR_CHALLENGE_INACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_STAKE (err u105))
(define-constant ERR_ALREADY_COMPLETED (err u106))
(define-constant ERR_INSUFFICIENT_BALANCE (err u107))
(define-constant ERR_INVALID_VERIFICATION (err u108))
(define-constant ERR_COOLDOWN_ACTIVE (err u109))
(define-constant ERR_ZONE_NOT_FOUND (err u110))
(define-constant ERR_INVALID_DIFFICULTY (err u111))
(define-constant ERR_POOL_EMPTY (err u112))
(define-constant ERR_STREAK_BROKEN (err u113))
(define-constant ERR_NFT_NOT_FOUND (err u114))
(define-constant ERR_TRANSFER_FAILED (err u115))

;; Platform configuration constants
(define-constant MIN_STAKE_AMOUNT u100000)
(define-constant MAX_STAKE_AMOUNT u1000000000)
(define-constant PLATFORM_FEE_PERCENT u5)
(define-constant VERIFICATION_THRESHOLD u3)
(define-constant COOLDOWN_PERIOD u144) ;; ~24 hours in blocks
(define-constant STREAK_BONUS_MULTIPLIER u10)
(define-constant MAX_VALIDATORS_PER_CHALLENGE u10)

;; ============================================================================
;; Data Variables
;; ============================================================================

(define-data-var next-challenge-id uint u1)
(define-data-var next-zone-id uint u1)
(define-data-var next-nft-id uint u1)
(define-data-var total-reward-pool uint u0)
(define-data-var platform-fee-pool uint u0)
(define-data-var contract-paused bool false)

;; ============================================================================
;; Data Maps
;; ============================================================================

;; Challenge structure
(define-map challenges
    uint
    {
        creator: principal,
        zone-id: uint,
        title: (string-ascii 100),
        description: (string-utf8 500),
        reward-amount: uint,
        difficulty: uint,
        latitude: int,
        longitude: int,
        radius: uint,
        start-block: uint,
        end-block: uint,
        max-completions: uint,
        current-completions: uint,
        stake-required: uint,
        active: bool,
        verification-type: (string-ascii 20),
        content-hash: (buff 32)
    }
)

;; Geographic zones
(define-map zones
    uint
    {
        name: (string-ascii 50),
        center-lat: int,
        center-long: int,
        radius: uint,
        challenge-count: uint,
        total-rewards-distributed: uint,
        multiplier: uint
    }
)

;; User profile and statistics
(define-map user-profiles
    principal
    {
        total-completed: uint,
        total-earned: uint,
        reputation-score: uint,
        current-streak: uint,
        longest-streak: uint,
        last-completion-block: uint,
        validator-score: uint,
        total-staked: uint,
        nft-count: uint
    }
)

;; Challenge completions tracking
(define-map completions
    {challenge-id: uint, user: principal}
    {
        completion-block: uint,
        reward-earned: uint,
        verification-hash: (buff 32),
        validated: bool,
        validator-count: uint,
        nft-minted: bool
    }
)

;; Validation system
(define-map validations
    {challenge-id: uint, completion-user: principal, validator: principal}
    {
        approved: bool,
        validation-block: uint,
        stake-locked: uint
    }
)

;; NFT achievements
(define-map achievement-nfts
    uint
    {
        owner: principal,
        achievement-type: (string-ascii 50),
        metadata-uri: (string-utf8 256),
        mint-block: uint,
        challenges-completed: uint,
        rarity: uint
    }
)

;; Staking pools for validators
(define-map validator-stakes
    principal
    {
        staked-amount: uint,
        locked-until-block: uint,
        validations-performed: uint,
        successful-validations: uint
    }
)

;; ============================================================================
;; Private Helper Functions
;; ============================================================================

(define-private (calculate-reward-with-bonuses (base-reward uint) (difficulty uint) (streak uint) (zone-multiplier uint))
    (let
        (
            (difficulty-bonus (/ (* base-reward difficulty) u10))
            (streak-bonus (if (>= streak u7)
                (* base-reward (/ (* streak STREAK_BONUS_MULTIPLIER) u100))
                u0))
            (zone-bonus (/ (* base-reward zone-multiplier) u100))
        )
        (+ base-reward difficulty-bonus streak-bonus zone-bonus)
    )
)

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount PLATFORM_FEE_PERCENT) u100)
)

(define-private (is-within-radius (lat1 int) (long1 int) (lat2 int) (long2 int) (radius uint))
    (let
        (
            (lat-diff (if (>= lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
            (long-diff (if (>= long1 long2) (- long1 long2) (- long2 long1)))
            (distance-squared (+ (* lat-diff lat-diff) (* long-diff long-diff)))
            (radius-squared (* (to-int radius) (to-int radius)))
        )
        (<= distance-squared radius-squared)
    )
)

(define-private (update-user-streak (user principal) (current-block uint))
    (let
        (
            (profile (default-to
                {
                    total-completed: u0,
                    total-earned: u0,
                    reputation-score: u0,
                    current-streak: u0,
                    longest-streak: u0,
                    last-completion-block: u0,
                    validator-score: u0,
                    total-staked: u0,
                    nft-count: u0
                }
                (map-get? user-profiles user)))
            (last-completion (get last-completion-block profile))
            (current-streak (get current-streak profile))
            (blocks-since-last (if (> last-completion u0) (- current-block last-completion) u0))
        )
        (if (or (is-eq last-completion u0) (<= blocks-since-last COOLDOWN_PERIOD))
            (+ current-streak u1)
            u1
        )
    )
)

(define-private (get-default-profile)
    {
        total-completed: u0,
        total-earned: u0,
        reputation-score: u0,
        current-streak: u0,
        longest-streak: u0,
        last-completion-block: u0,
        validator-score: u0,
        total-staked: u0,
        nft-count: u0
    }
)

;; ============================================================================
;; Zone Management Functions
;; ============================================================================

(define-public (create-zone (name (string-ascii 50)) (center-lat int) (center-long int) (radius uint) (multiplier uint))
    (let
        (
            (zone-id (var-get next-zone-id))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (and (> radius u0) (<= multiplier u200)) ERR_INVALID_PARAMS)
        
        (map-set zones zone-id
            {
                name: name,
                center-lat: center-lat,
                center-long: center-long,
                radius: radius,
                challenge-count: u0,
                total-rewards-distributed: u0,
                multiplier: multiplier
            }
        )
        (var-set next-zone-id (+ zone-id u1))
        (ok zone-id)
    )
)

(define-read-only (get-zone (zone-id uint))
    (ok (map-get? zones zone-id))
)

;; ============================================================================
;; Challenge Creation and Management
;; ============================================================================

(define-public (create-challenge
    (zone-id uint)
    (title (string-ascii 100))
    (description (string-utf8 500))
    (reward-amount uint)
    (difficulty uint)
    (latitude int)
    (longitude int)
    (radius uint)
    (duration-blocks uint)
    (max-completions uint)
    (stake-required uint)
    (verification-type (string-ascii 20))
    (content-hash (buff 32))
)
    (let
        (
            (challenge-id (var-get next-challenge-id))
            (zone (unwrap! (map-get? zones zone-id) ERR_ZONE_NOT_FOUND))
            (platform-fee (calculate-platform-fee reward-amount))
            (total-cost (+ reward-amount platform-fee))
        )
        (asserts! (and (>= difficulty u1) (<= difficulty u5)) ERR_INVALID_DIFFICULTY)
        (asserts! (> reward-amount u0) ERR_INVALID_PARAMS)
        (asserts! (> max-completions u0) ERR_INVALID_PARAMS)
        (asserts! (>= stake-required MIN_STAKE_AMOUNT) ERR_INVALID_PARAMS)
        (asserts! (> duration-blocks u0) ERR_INVALID_PARAMS)
        (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
        
        (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
        
        (map-set challenges challenge-id
            {
                creator: tx-sender,
                zone-id: zone-id,
                title: title,
                description: description,
                reward-amount: reward-amount,
                difficulty: difficulty,
                latitude: latitude,
                longitude: longitude,
                radius: radius,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration-blocks),
                max-completions: max-completions,
                current-completions: u0,
                stake-required: stake-required,
                active: true,
                verification-type: verification-type,
                content-hash: content-hash
            }
        )
        
        (map-set zones zone-id
            (merge zone {challenge-count: (+ (get challenge-count zone) u1)})
        )
        
        (var-set total-reward-pool (+ (var-get total-reward-pool) reward-amount))
        (var-set platform-fee-pool (+ (var-get platform-fee-pool) platform-fee))
        (var-set next-challenge-id (+ challenge-id u1))
        
        (ok challenge-id)
    )
)

(define-public (deactivate-challenge (challenge-id uint))
    (let
        (
            (challenge (unwrap! (map-get? challenges challenge-id) ERR_CHALLENGE_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get creator challenge)) ERR_UNAUTHORIZED)
        (asserts! (get active challenge) ERR_CHALLENGE_INACTIVE)
        
        (ok (map-set challenges challenge-id
            (merge challenge {active: false})
        ))
    )
)

;; ============================================================================
;; Challenge Completion
;; ============================================================================

(define-public (complete-challenge
    (challenge-id uint)
    (user-latitude int)
    (user-longitude int)
    (verification-hash (buff 32))
)
    (let
        (
            (challenge (unwrap! (map-get? challenges challenge-id) ERR_CHALLENGE_NOT_FOUND))
            (zone (unwrap! (map-get? zones (get zone-id challenge)) ERR_ZONE_NOT_FOUND))
            (new-streak (update-user-streak tx-sender stacks-block-height))
            (is-automatic (is-eq (get verification-type challenge) "automatic"))
        )
        (asserts! (get active challenge) ERR_CHALLENGE_INACTIVE)
        (asserts! (< stacks-block-height (get end-block challenge)) ERR_CHALLENGE_EXPIRED)
        (asserts! (< (get current-completions challenge) (get max-completions challenge)) ERR_ALREADY_COMPLETED)
        (asserts! (is-none (map-get? completions {challenge-id: challenge-id, user: tx-sender})) ERR_ALREADY_COMPLETED)
        (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
        (asserts! (is-within-radius
            user-latitude
            user-longitude
            (get latitude challenge)
            (get longitude challenge)
            (get radius challenge))
            ERR_INVALID_VERIFICATION
        )
        
        (map-set completions {challenge-id: challenge-id, user: tx-sender}
            {
                completion-block: stacks-block-height,
                reward-earned: u0,
                verification-hash: verification-hash,
                validated: is-automatic,
                validator-count: u0,
                nft-minted: false
            }
        )
        
        (map-set challenges challenge-id
            (merge challenge {current-completions: (+ (get current-completions challenge) u1)})
        )
        
        (if is-automatic
            (begin
                (unwrap-panic (process-and-distribute-reward challenge-id tx-sender zone new-streak challenge))
                (ok true)
            )
            (ok true)
        )
    )
)

;; ============================================================================
;; Reward Processing
;; ============================================================================

(define-private (process-and-distribute-reward 
    (challenge-id uint) 
    (user principal) 
    (zone {name: (string-ascii 50), center-lat: int, center-long: int, radius: uint, challenge-count: uint, total-rewards-distributed: uint, multiplier: uint}) 
    (streak uint) 
    (challenge {creator: principal, zone-id: uint, title: (string-ascii 100), description: (string-utf8 500), reward-amount: uint, difficulty: uint, latitude: int, longitude: int, radius: uint, start-block: uint, end-block: uint, max-completions: uint, current-completions: uint, stake-required: uint, active: bool, verification-type: (string-ascii 20), content-hash: (buff 32)}))
    (let
        (
            (base-reward (get reward-amount challenge))
            (final-reward (calculate-reward-with-bonuses
                base-reward
                (get difficulty challenge)
                streak
                (get multiplier zone)))
            (profile (default-to (get-default-profile) (map-get? user-profiles user)))
            (completion (unwrap! (map-get? completions {challenge-id: challenge-id, user: user}) ERR_INVALID_PARAMS))
            (new-total-completed (+ (get total-completed profile) u1))
            (new-longest-streak (if (> streak (get longest-streak profile)) streak (get longest-streak profile)))
        )
        (try! (as-contract (stx-transfer? final-reward tx-sender user)))
        
        (map-set completions {challenge-id: challenge-id, user: user}
            (merge completion {reward-earned: final-reward, validated: true})
        )
        
        (map-set user-profiles user
            {
                total-completed: new-total-completed,
                total-earned: (+ (get total-earned profile) final-reward),
                reputation-score: (+ (get reputation-score profile) (* (get difficulty challenge) u10)),
                current-streak: streak,
                longest-streak: new-longest-streak,
                last-completion-block: stacks-block-height,
                validator-score: (get validator-score profile),
                total-staked: (get total-staked profile),
                nft-count: (get nft-count profile)
            }
        )
        
        (map-set zones (get zone-id challenge)
            (merge zone {total-rewards-distributed: (+ (get total-rewards-distributed zone) final-reward)})
        )
        
        (mint-milestone-nft-if-eligible user new-total-completed)
    )
)

(define-private (mint-milestone-nft-if-eligible (user principal) (total-completed uint))
    (if (is-eq total-completed u10)
        (mint-achievement-nft user "EXPLORER" u1)
        (if (is-eq total-completed u50)
            (mint-achievement-nft user "ADVENTURER" u2)
            (if (is-eq total-completed u100)
                (mint-achievement-nft user "MASTER" u3)
                (if (is-eq total-completed u500)
                    (mint-achievement-nft user "LEGEND" u4)
                    (ok u0)
                )
            )
        )
    )
)

(define-private (mint-achievement-nft (user principal) (achievement-type (string-ascii 50)) (rarity uint))
    (let
        (
            (nft-id (var-get next-nft-id))
            (profile (unwrap! (map-get? user-profiles user) ERR_INVALID_PARAMS))
        )
        (map-set achievement-nfts nft-id
            {
                owner: user,
                achievement-type: achievement-type,
                metadata-uri: u"ipfs://achievement-metadata",
                mint-block: stacks-block-height,
                challenges-completed: (get total-completed profile),
                rarity: rarity
            }
        )
        (map-set user-profiles user
            (merge profile {nft-count: (+ (get nft-count profile) u1)})
        )
        (var-set next-nft-id (+ nft-id u1))
        (ok nft-id)
    )
)

;; ============================================================================
;; Validator System
;; ============================================================================

(define-public (stake-as-validator (amount uint))
    (let
        (
            (current-stake (default-to
                {
                    staked-amount: u0,
                    locked-until-block: u0,
                    validations-performed: u0,
                    successful-validations: u0
                }
                (map-get? validator-stakes tx-sender)))
        )
        (asserts! (>= amount MIN_STAKE_AMOUNT) ERR_INSUFFICIENT_STAKE)
        (asserts! (<= amount MAX_STAKE_AMOUNT) ERR_INVALID_PARAMS)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (ok (map-set validator-stakes tx-sender
            {
                staked-amount: (+ (get staked-amount current-stake) amount),
                locked-until-block: (+ stacks-block-height (* u144 u30)),
                validations-performed: (get validations-performed current-stake),
                successful-validations: (get successful-validations current-stake)
            }
        ))
    )
)

(define-public (validate-completion (challenge-id uint) (completion-user principal) (approved bool))
    (let
        (
            (validator-stake (unwrap! (map-get? validator-stakes tx-sender) ERR_INSUFFICIENT_STAKE))
            (challenge (unwrap! (map-get? challenges challenge-id) ERR_CHALLENGE_NOT_FOUND))
            (completion (unwrap! (map-get? completions {challenge-id: challenge-id, user: completion-user}) ERR_INVALID_VERIFICATION))
            (zone (unwrap! (map-get? zones (get zone-id challenge)) ERR_ZONE_NOT_FOUND))
            (new-validator-count (+ (get validator-count completion) u1))
        )
        (asserts! (>= (get staked-amount validator-stake) (get stake-required challenge)) ERR_INSUFFICIENT_STAKE)
        (asserts! (is-none (map-get? validations {challenge-id: challenge-id, completion-user: completion-user, validator: tx-sender})) ERR_ALREADY_COMPLETED)
        (asserts! (< (get validator-count completion) MAX_VALIDATORS_PER_CHALLENGE) ERR_INVALID_PARAMS)
        
        (map-set validations {challenge-id: challenge-id, completion-user: completion-user, validator: tx-sender}
            {
                approved: approved,
                validation-block: stacks-block-height,
                stake-locked: (get stake-required challenge)
            }
        )
        
        (map-set completions {challenge-id: challenge-id, user: completion-user}
            (merge completion {validator-count: new-validator-count})
        )
        
        (map-set validator-stakes tx-sender
            (merge validator-stake {validations-performed: (+ (get validations-performed validator-stake) u1)})
        )
        
        (if (>= new-validator-count VERIFICATION_THRESHOLD)
            (begin
                (unwrap-panic (process-and-distribute-reward 
                    challenge-id 
                    completion-user 
                    zone 
                    (update-user-streak completion-user stacks-block-height) 
                    challenge
                ))
                (ok true)
            )
            (ok true)
        )
    )
)

(define-public (unstake-validator (amount uint))
    (let
        (
            (stake (unwrap! (map-get? validator-stakes tx-sender) ERR_INSUFFICIENT_STAKE))
        )
        (asserts! (>= (get staked-amount stake) amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (>= stacks-block-height (get locked-until-block stake)) ERR_COOLDOWN_ACTIVE)
        
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        
        (ok (map-set validator-stakes tx-sender
            (merge stake {staked-amount: (- (get staked-amount stake) amount)})
        ))
    )
)

;; ============================================================================
;; Read-Only Functions
;; ============================================================================

(define-read-only (get-challenge (challenge-id uint))
    (ok (map-get? challenges challenge-id))
)

(define-read-only (get-user-profile (user principal))
    (ok (map-get? user-profiles user))
)

(define-read-only (get-completion (challenge-id uint) (user principal))
    (ok (map-get? completions {challenge-id: challenge-id, user: user}))
)

(define-read-only (get-validator-stake (validator principal))
    (ok (map-get? validator-stakes validator))
)

(define-read-only (get-achievement-nft (nft-id uint))
    (ok (map-get? achievement-nfts nft-id))
)

(define-read-only (get-platform-stats)
    (ok {
        total-challenges: (var-get next-challenge-id),
        total-zones: (var-get next-zone-id),
        total-nfts: (var-get next-nft-id),
        total-reward-pool: (var-get total-reward-pool),
        platform-fee-pool: (var-get platform-fee-pool),
        contract-paused: (var-get contract-paused)
    })
)

(define-read-only (calculate-potential-reward (challenge-id uint) (user principal))
    (let
        (
            (challenge (unwrap! (map-get? challenges challenge-id) ERR_CHALLENGE_NOT_FOUND))
            (profile (default-to (get-default-profile) (map-get? user-profiles user)))
            (zone (unwrap! (map-get? zones (get zone-id challenge)) ERR_ZONE_NOT_FOUND))
            (streak (get current-streak profile))
        )
        (ok (calculate-reward-with-bonuses
            (get reward-amount challenge)
            (get difficulty challenge)
            streak
            (get multiplier zone)))
    )
)

;; ============================================================================
;; Admin Functions
;; ============================================================================

(define-public (pause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set contract-paused true)
        (ok true)
    )
)

(define-public (resume-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set contract-paused false)
        (ok true)
    )
)

(define-public (withdraw-platform-fees (amount uint))
    (let
        (
            (fee-pool (var-get platform-fee-pool))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= amount fee-pool) ERR_INSUFFICIENT_BALANCE)
        
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
        (var-set platform-fee-pool (- fee-pool amount))
        (ok true)
    )
)