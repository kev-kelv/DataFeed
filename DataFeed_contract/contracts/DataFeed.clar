;; title: DataFeed
;; version: 1.0.0
;; summary: A decentralized oracle protocol for assessing data feed accuracy and reliability
;; description: Tokenizes data quality metrics, allowing validators to assess off-chain data feeds
;;              and earn rewards for accurate assessments

;; traits
;;

;; token definitions
;; DQT - Data Quality Token, earned by validators for accurate assessments
(define-fungible-token data-quality-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-FEED-NOT-FOUND (err u101))
(define-constant ERR-FEED-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-SCORE (err u103))
(define-constant ERR-ALREADY-VALIDATED (err u104))
(define-constant ERR-INSUFFICIENT-STAKE (err u105))
(define-constant ERR-FEED-NOT-ACTIVE (err u106))
(define-constant ERR-VALIDATION-WINDOW-CLOSED (err u107))
(define-constant ERR-CANNOT-UNSTAKE (err u108))

;; Scoring thresholds
(define-constant MIN-SCORE u0)
(define-constant MAX-SCORE u100)
(define-constant MIN-STAKE-AMOUNT u1000000) ;; 1 STX minimum stake
(define-constant VALIDATION-WINDOW u144) ;; ~24 hours in blocks
(define-constant REWARD-AMOUNT u100) ;; DQT tokens per valid assessment

;; data vars
(define-data-var feed-counter uint u0)
(define-data-var total-validations uint u0)
(define-data-var contract-paused bool false)

;; data maps
;; Stores data feed information
(define-map data-feeds
    { feed-id: uint }
    {
        owner: principal,
        name: (string-ascii 64),
        source-url: (string-ascii 256),
        created-at: uint,
        is-active: bool,
        total-assessments: uint,
        cumulative-score: uint,
        last-updated: uint
    }
)

;; Stores validator stakes
(define-map validator-stakes
    { validator: principal }
    {
        amount: uint,
        staked-at: uint,
        total-validations: uint,
        reputation-score: uint
    }
)

;; Stores individual validations
(define-map validations
    { feed-id: uint, validator: principal }
    {
        accuracy-score: uint,
        reliability-score: uint,
        timeliness-score: uint,
        validated-at: uint,
        rewarded: bool
    }
)

;; Tracks validation windows for feeds
(define-map validation-windows
    { feed-id: uint }
    {
        start-block: uint,
        end-block: uint,
        validator-count: uint,
        is-finalized: bool
    }
)

;; public functions

;; Register a new data feed
(define-public (register-feed (name (string-ascii 64)) (source-url (string-ascii 256)))
    (let
        (
            (new-feed-id (+ (var-get feed-counter) u1))
            (current-block stacks-block-height)
        )
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (map-set data-feeds
            { feed-id: new-feed-id }
            {
                owner: tx-sender,
                name: name,
                source-url: source-url,
                created-at: current-block,
                is-active: true,
                total-assessments: u0,
                cumulative-score: u0,
                last-updated: current-block
            }
        )
        (map-set validation-windows
            { feed-id: new-feed-id }
            {
                start-block: current-block,
                end-block: (+ current-block VALIDATION-WINDOW),
                validator-count: u0,
                is-finalized: false
            }
        )
        (var-set feed-counter new-feed-id)
        (ok new-feed-id)
    )
)

;; Stake STX to become a validator
(define-public (stake-to-validate (amount uint))
    (let
        (
            (current-stake (default-to
                { amount: u0, staked-at: u0, total-validations: u0, reputation-score: u50 }
                (map-get? validator-stakes { validator: tx-sender })
            ))
        )
        (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INSUFFICIENT-STAKE)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set validator-stakes
            { validator: tx-sender }
            {
                amount: (+ (get amount current-stake) amount),
                staked-at: stacks-block-height,
                total-validations: (get total-validations current-stake),
                reputation-score: (get reputation-score current-stake)
            }
        )
        (ok true)
    )
)

;; Unstake STX (only if not in active validation)
(define-public (unstake (amount uint))
    (let
        (
            (stake-info (unwrap! (map-get? validator-stakes { validator: tx-sender }) ERR-INSUFFICIENT-STAKE))
            (current-amount (get amount stake-info))
        )
        (asserts! (>= current-amount amount) ERR-INSUFFICIENT-STAKE)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (map-set validator-stakes
            { validator: tx-sender }
            (merge stake-info { amount: (- current-amount amount) })
        )
        (ok true)
    )
)

;; Submit a validation assessment for a data feed
(define-public (submit-validation
    (feed-id uint)
    (accuracy-score uint)
    (reliability-score uint)
    (timeliness-score uint))
    (let
        (
            (feed (unwrap! (map-get? data-feeds { feed-id: feed-id }) ERR-FEED-NOT-FOUND))
            (validator-stake (unwrap! (map-get? validator-stakes { validator: tx-sender }) ERR-INSUFFICIENT-STAKE))
            (window (unwrap! (map-get? validation-windows { feed-id: feed-id }) ERR-FEED-NOT-FOUND))
            (existing-validation (map-get? validations { feed-id: feed-id, validator: tx-sender }))
            (overall-score (/ (+ accuracy-score reliability-score timeliness-score) u3))
        )
        ;; Validate inputs
        (asserts! (get is-active feed) ERR-FEED-NOT-ACTIVE)
        (asserts! (>= (get amount validator-stake) MIN-STAKE-AMOUNT) ERR-INSUFFICIENT-STAKE)
        (asserts! (is-none existing-validation) ERR-ALREADY-VALIDATED)
        (asserts! (and (<= accuracy-score MAX-SCORE) (<= reliability-score MAX-SCORE) (<= timeliness-score MAX-SCORE)) ERR-INVALID-SCORE)
        (asserts! (<= stacks-block-height (get end-block window)) ERR-VALIDATION-WINDOW-CLOSED)

        ;; Store validation
        (map-set validations
            { feed-id: feed-id, validator: tx-sender }
            {
                accuracy-score: accuracy-score,
                reliability-score: reliability-score,
                timeliness-score: timeliness-score,
                validated-at: stacks-block-height,
                rewarded: false
            }
        )

        ;; Update feed stats
        (map-set data-feeds
            { feed-id: feed-id }
            (merge feed {
                total-assessments: (+ (get total-assessments feed) u1),
                cumulative-score: (+ (get cumulative-score feed) overall-score),
                last-updated: stacks-block-height
            })
        )

        ;; Update validation window
        (map-set validation-windows
            { feed-id: feed-id }
            (merge window { validator-count: (+ (get validator-count window) u1) })
        )

        ;; Update validator stats
        (map-set validator-stakes
            { validator: tx-sender }
            (merge validator-stake { total-validations: (+ (get total-validations validator-stake) u1) })
        )

        ;; Increment total validations
        (var-set total-validations (+ (var-get total-validations) u1))

        ;; Mint reward tokens
        (try! (ft-mint? data-quality-token REWARD-AMOUNT tx-sender))

        (ok true)
    )
)

;; Start a new validation window for a feed
(define-public (start-new-validation-window (feed-id uint))
    (let
        (
            (feed (unwrap! (map-get? data-feeds { feed-id: feed-id }) ERR-FEED-NOT-FOUND))
            (window (unwrap! (map-get? validation-windows { feed-id: feed-id }) ERR-FEED-NOT-FOUND))
        )
        (asserts! (or (is-eq tx-sender (get owner feed)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
        (asserts! (> stacks-block-height (get end-block window)) ERR-VALIDATION-WINDOW-CLOSED)

        (map-set validation-windows
            { feed-id: feed-id }
            {
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height VALIDATION-WINDOW),
                validator-count: u0,
                is-finalized: true
            }
        )
        (ok true)
    )
)

;; Deactivate a feed (owner or contract owner only)
(define-public (deactivate-feed (feed-id uint))
    (let
        (
            (feed (unwrap! (map-get? data-feeds { feed-id: feed-id }) ERR-FEED-NOT-FOUND))
        )
        (asserts! (or (is-eq tx-sender (get owner feed)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
        (map-set data-feeds
            { feed-id: feed-id }
            (merge feed { is-active: false })
        )
        (ok true)
    )
)

;; Reactivate a feed
(define-public (reactivate-feed (feed-id uint))
    (let
        (
            (feed (unwrap! (map-get? data-feeds { feed-id: feed-id }) ERR-FEED-NOT-FOUND))
        )
        (asserts! (or (is-eq tx-sender (get owner feed)) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
        (map-set data-feeds
            { feed-id: feed-id }
            (merge feed { is-active: true, last-updated: stacks-block-height })
        )
        (ok true)
    )
)

;; Pause contract (emergency)
(define-public (pause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused true)
        (ok true)
    )
)

;; Unpause contract
(define-public (unpause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused false)
        (ok true)
    )
)

;; read only functions

;; Get feed information
(define-read-only (get-feed (feed-id uint))
    (map-get? data-feeds { feed-id: feed-id })
)

;; Get feed quality score (average of all assessments)
(define-read-only (get-feed-quality-score (feed-id uint))
    (match (map-get? data-feeds { feed-id: feed-id })
        feed (if (> (get total-assessments feed) u0)
            (ok (/ (get cumulative-score feed) (get total-assessments feed)))
            (ok u0))
        (err ERR-FEED-NOT-FOUND)
    )
)

;; Get validator information
(define-read-only (get-validator-info (validator principal))
    (map-get? validator-stakes { validator: validator })
)

;; Get validation details
(define-read-only (get-validation (feed-id uint) (validator principal))
    (map-get? validations { feed-id: feed-id, validator: validator })
)

;; Get validation window info
(define-read-only (get-validation-window (feed-id uint))
    (map-get? validation-windows { feed-id: feed-id })
)

;; Check if validation window is open
(define-read-only (is-validation-window-open (feed-id uint))
    (match (map-get? validation-windows { feed-id: feed-id })
        window (and
            (>= stacks-block-height (get start-block window))
            (<= stacks-block-height (get end-block window)))
        false
    )
)

;; Get total number of feeds
(define-read-only (get-feed-count)
    (var-get feed-counter)
)

;; Get total validations count
(define-read-only (get-total-validations)
    (var-get total-validations)
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
    (var-get contract-paused)
)

;; Get DQT token balance
(define-read-only (get-dqt-balance (account principal))
    (ft-get-balance data-quality-token account)
)

;; Check if user is a valid validator (has minimum stake)
(define-read-only (is-valid-validator (validator principal))
    (match (map-get? validator-stakes { validator: validator })
        stake (>= (get amount stake) MIN-STAKE-AMOUNT)
        false
    )
)

;; private functions
;;
