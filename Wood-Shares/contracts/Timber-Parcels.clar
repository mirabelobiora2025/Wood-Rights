;; Sustainable Forestry Asset Tokenization Platform Smart Contract
;; This contract enables fractional ownership of forest timber rights through tokenization.
;; Forest owners can register parcels, issue tokens representing ownership shares, and
;; distribute harvest revenues to token holders based on environmental compliance verification.

;; Contract administrator principal
(define-constant contract-administrator tx-sender)

;; Geographic coordinate boundaries for validation (stored as micro-degrees)
(define-constant maximum-latitude-value 90000000)
(define-constant minimum-latitude-value (- 90000000))
(define-constant maximum-longitude-value 180000000)
(define-constant minimum-longitude-value (- 180000000))

;; Sustainability and reputation thresholds
(define-constant maximum-sustainability-score u100)
(define-constant minimum-reputation-score u100)
(define-constant percentage-multiplier u100)

;; Error codes for transaction failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-PARCEL-NOT-FOUND (err u101))
(define-constant ERR-RESOURCE-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-INVALID-TIMESTAMP (err u105))
(define-constant ERR-HARVEST-EXPIRED (err u106))
(define-constant ERR-HARVEST-NOT-READY (err u107))
(define-constant ERR-INVALID-COORDINATES (err u108))
(define-constant ERR-INVALID-SPECIES (err u109))
(define-constant ERR-TRANSFER-FAILED (err u110))
(define-constant ERR-INVALID-INPUT (err u111))

;; Fungible token representing fractional timber rights ownership
(define-fungible-token forestry-share-token)

;; Global platform state tracking
(define-data-var total-parcels-count uint u0)
(define-data-var platform-paused bool false)
(define-data-var timber-price-per-unit uint u1000000)

;; Comprehensive forest parcel information storage
(define-map parcel-registry uint {
    owner-principal: principal,
    latitude-coordinate: int,
    longitude-coordinate: int,
    hectare-size: uint,
    primary-species: (string-ascii 50),
    estimated-volume: uint,
    planting-date: uint,
    harvest-date: uint,
    certification-info: (string-ascii 100),
    total-token-supply: uint,
    remaining-token-supply: uint,
    token-unit-price: uint,
    is-verified: bool,
    is-harvested: bool,
    metadata-uri: (optional (string-ascii 256))
})

;; Individual token holdings per user per parcel
(define-map ownership-ledger { 
    holder-principal: principal, 
    parcel-identifier: uint 
} uint)

;; Transaction history for each parcel
(define-map transaction-history uint {
    buyer-principal: principal,
    seller-principal: principal,
    token-amount: uint,
    transaction-value: uint,
    transaction-timestamp: uint
})

;; Environmental audit records post-harvest
(define-map audit-records uint {
    parcel-identifier: uint,
    harvested-volume: uint,
    completion-timestamp: uint,
    auditor-principal: principal,
    compliance-score: uint,
    report-uri: (string-ascii 256)
})

;; User account information and reputation tracking
(define-map user-profiles principal {
    reputation-score: uint,
    transaction-count: uint,
    is-verified: bool,
    registration-timestamp: uint
})

;; Authorized environmental auditors registry
(define-map auditor-whitelist principal bool)

;; Retrieve complete parcel information by identifier
(define-read-only (get-parcel-details (parcel-id uint))
    (map-get? parcel-registry parcel-id))

;; Check token balance for specific user and parcel combination
(define-read-only (get-token-balance (user-principal principal) (parcel-id uint))
    (default-to u0 (map-get? ownership-ledger { 
        holder-principal: user-principal, 
        parcel-identifier: parcel-id 
    })))

;; Query total number of registered forest parcels
(define-read-only (get-total-parcels)
    (var-get total-parcels-count))

;; Check if platform operations are currently suspended
(define-read-only (get-platform-status)
    (var-get platform-paused))

;; Retrieve user profile and reputation information
(define-read-only (get-user-profile (user-principal principal))
    (map-get? user-profiles user-principal))

;; Get environmental audit report for completed harvest
(define-read-only (get-audit-report (parcel-id uint))
    (map-get? audit-records parcel-id))

;; Verify if address is authorized environmental auditor
(define-read-only (is-authorized-auditor (auditor-principal principal))
    (default-to false (map-get? auditor-whitelist auditor-principal)))

;; Calculate total value of token holdings for a parcel
(define-read-only (calculate-token-value (parcel-id uint) (token-quantity uint))
    (match (map-get? parcel-registry parcel-id)
        parcel-info (ok (* token-quantity (get token-unit-price parcel-info)))
        ERR-PARCEL-NOT-FOUND
    ))

;; Determine if parcel has reached harvest readiness
(define-read-only (is-harvest-ready (parcel-id uint))
    (match (map-get? parcel-registry parcel-id)
        parcel-info
        (let ((current-block block-height))
            (if (>= current-block (get harvest-date parcel-info))
                (ok true)
                (ok false)
            )
        )
        ERR-PARCEL-NOT-FOUND
    ))

;; Validate geographic coordinates are within acceptable bounds
(define-private (coordinates-are-valid (latitude int) (longitude int))
    (and 
        (>= latitude minimum-latitude-value) 
        (<= latitude maximum-latitude-value) 
        (>= longitude minimum-longitude-value) 
        (<= longitude maximum-longitude-value)))

;; Validate species name is not empty
(define-private (species-name-valid (species-name (string-ascii 50)))
    (> (len species-name) u0))

;; Update user transaction counter and activity record
(define-private (record-user-activity (user-principal principal))
    (let ((current-profile (default-to
                { 
                    reputation-score: minimum-reputation-score, 
                    transaction-count: u0, 
                    is-verified: false, 
                    registration-timestamp: block-height 
                }
                (map-get? user-profiles user-principal))))
        (map-set user-profiles user-principal (merge current-profile {
            transaction-count: (+ (get transaction-count current-profile) u1)
        }))
    ))

;; Initialize user profile with default values if not exists
(define-public (initialize-user-profile)
    (let ((registration-block block-height))
        (begin
            (if (is-none (map-get? user-profiles tx-sender))
                (map-set user-profiles tx-sender {
                    reputation-score: minimum-reputation-score,
                    transaction-count: u0,
                    is-verified: false,
                    registration-timestamp: registration-block
                })
                true
            )
            (ok true)
        )
    ))

;; Register new forest parcel with complete details and tokenization parameters
(define-public (register-parcel
    (latitude-coordinate int)
    (longitude-coordinate int)
    (hectare-size uint)
    (primary-species (string-ascii 50))
    (estimated-volume uint)
    (planting-date uint)
    (harvest-date uint)
    (certification-info (string-ascii 100))
    (total-token-supply uint)
    (token-unit-price uint)
    (metadata-uri (optional (string-ascii 256))))
    (let ((new-parcel-id (+ (var-get total-parcels-count) u1))
          (current-block block-height))
        
        ;; Validate platform is operational
        (asserts! (not (var-get platform-paused)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate geographic coordinates
        (asserts! (coordinates-are-valid latitude-coordinate longitude-coordinate) ERR-INVALID-COORDINATES)
        
        ;; Validate species information
        (asserts! (species-name-valid primary-species) ERR-INVALID-SPECIES)
        
        ;; Validate numerical inputs
        (asserts! (> hectare-size u0) ERR-INVALID-AMOUNT)
        (asserts! (> estimated-volume u0) ERR-INVALID-AMOUNT)
        (asserts! (> total-token-supply u0) ERR-INVALID-AMOUNT)
        (asserts! (> token-unit-price u0) ERR-INVALID-AMOUNT)
        
        ;; Validate timestamp logic
        (asserts! (> harvest-date current-block) ERR-INVALID-TIMESTAMP)
        (asserts! (> harvest-date planting-date) ERR-INVALID-TIMESTAMP)
        
        ;; Validate certification details provided
        (asserts! (> (len certification-info) u0) ERR-INVALID-INPUT)
        
        ;; Validate optional metadata if provided
        (if (is-some metadata-uri)
            (asserts! (> (len (unwrap-panic metadata-uri)) u0) ERR-INVALID-INPUT)
            true
        )

        ;; Ensure user profile exists
        (unwrap-panic (initialize-user-profile))

        ;; Store parcel information in registry
        (map-set parcel-registry new-parcel-id {
            owner-principal: tx-sender,
            latitude-coordinate: latitude-coordinate,
            longitude-coordinate: longitude-coordinate,
            hectare-size: hectare-size,
            primary-species: primary-species,
            estimated-volume: estimated-volume,
            planting-date: planting-date,
            harvest-date: harvest-date,
            certification-info: certification-info,
            total-token-supply: total-token-supply,
            remaining-token-supply: total-token-supply,
            token-unit-price: token-unit-price,
            is-verified: false,
            is-harvested: false,
            metadata-uri: metadata-uri
        })

        ;; Allocate all tokens to parcel owner initially
        (map-set ownership-ledger { 
            holder-principal: tx-sender, 
            parcel-identifier: new-parcel-id 
        } total-token-supply)

        ;; Increment global parcel counter
        (var-set total-parcels-count new-parcel-id)

        (ok new-parcel-id)
    ))

;; Purchase timber rights tokens from parcel owner
(define-public (purchase-tokens (parcel-id uint) (token-quantity uint))
    (let ((parcel-info (unwrap! (map-get? parcel-registry parcel-id) ERR-PARCEL-NOT-FOUND))
          (purchase-cost (* token-quantity (get token-unit-price parcel-info)))
          (parcel-owner (get owner-principal parcel-info))
          (buyer-balance (get-token-balance tx-sender parcel-id))
          (owner-balance (get-token-balance parcel-owner parcel-id)))
        
        ;; Validate platform is operational
        (asserts! (not (var-get platform-paused)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate purchase amount
        (asserts! (> token-quantity u0) ERR-INVALID-AMOUNT)
        
        ;; Verify sufficient tokens available
        (asserts! (<= token-quantity (get remaining-token-supply parcel-info)) ERR-INSUFFICIENT-BALANCE)
        
        ;; Prevent self-purchase
        (asserts! (not (is-eq tx-sender parcel-owner)) ERR-UNAUTHORIZED-ACCESS)

        ;; Ensure buyer profile exists
        (unwrap-panic (initialize-user-profile))

        ;; Transfer payment to parcel owner
        (try! (stx-transfer? purchase-cost tx-sender parcel-owner))

        ;; Update buyer token holdings
        (map-set ownership-ledger { 
            holder-principal: tx-sender, 
            parcel-identifier: parcel-id 
        } (+ buyer-balance token-quantity))
        
        ;; Deduct tokens from owner holdings
        (map-set ownership-ledger { 
            holder-principal: parcel-owner, 
            parcel-identifier: parcel-id 
        } (- owner-balance token-quantity))

        ;; Update remaining available tokens
        (map-set parcel-registry parcel-id (merge parcel-info {
            remaining-token-supply: (- (get remaining-token-supply parcel-info) token-quantity)
        }))

        ;; Record transaction details
        (map-set transaction-history parcel-id {
            buyer-principal: tx-sender,
            seller-principal: parcel-owner,
            token-amount: token-quantity,
            transaction-value: purchase-cost,
            transaction-timestamp: block-height
        })

        ;; Update activity records for both parties
        (record-user-activity tx-sender)
        (record-user-activity parcel-owner)

        (ok true)
    ))

;; Transfer tokens between platform users
(define-public (transfer-tokens (recipient-principal principal) (parcel-id uint) (token-quantity uint))
    (let ((sender-balance (get-token-balance tx-sender parcel-id))
          (recipient-balance (get-token-balance recipient-principal parcel-id)))
        
        ;; Validate platform is operational
        (asserts! (not (var-get platform-paused)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate transfer amount
        (asserts! (> token-quantity u0) ERR-INVALID-AMOUNT)
        
        ;; Verify sufficient balance
        (asserts! (>= sender-balance token-quantity) ERR-INSUFFICIENT-BALANCE)
        
        ;; Prevent self-transfer
        (asserts! (not (is-eq tx-sender recipient-principal)) ERR-UNAUTHORIZED-ACCESS)

        ;; Update sender balance
        (map-set ownership-ledger { 
            holder-principal: tx-sender, 
            parcel-identifier: parcel-id 
        } (- sender-balance token-quantity))
        
        ;; Update recipient balance
        (map-set ownership-ledger { 
            holder-principal: recipient-principal, 
            parcel-identifier: parcel-id 
        } (+ recipient-balance token-quantity))

        ;; Record activity for both users
        (record-user-activity tx-sender)
        (record-user-activity recipient-principal)

        (ok true)
    ))

;; Mark parcel as environmentally verified by authorized auditor
(define-public (verify-environmental-compliance (parcel-id uint))
    (let ((parcel-info (unwrap! (map-get? parcel-registry parcel-id) ERR-PARCEL-NOT-FOUND)))
        
        ;; Validate parcel ID
        (asserts! (> parcel-id u0) ERR-INVALID-INPUT)
        
        ;; Verify auditor authorization
        (asserts! (is-authorized-auditor tx-sender) ERR-UNAUTHORIZED-ACCESS)

        ;; Update verification status
        (map-set parcel-registry parcel-id (merge parcel-info {
            is-verified: true
        }))

        (ok true)
    ))

;; Submit post-harvest environmental audit report
(define-public (submit-audit-report
    (parcel-id uint)
    (harvested-volume uint)
    (compliance-score uint)
    (report-uri (string-ascii 256)))
    (let ((parcel-info (unwrap! (map-get? parcel-registry parcel-id) ERR-PARCEL-NOT-FOUND))
          (submission-block block-height))
        
        ;; Verify auditor authorization
        (asserts! (is-authorized-auditor tx-sender) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Verify harvest date has passed
        (asserts! (>= submission-block (get harvest-date parcel-info)) ERR-HARVEST-NOT-READY)
        
        ;; Validate harvested volume
        (asserts! (> harvested-volume u0) ERR-INVALID-AMOUNT)
        
        ;; Validate compliance score within bounds
        (asserts! (<= compliance-score maximum-sustainability-score) ERR-INVALID-AMOUNT)
        
        ;; Validate report URI provided
        (asserts! (> (len report-uri) u0) ERR-INVALID-INPUT)

        ;; Store audit record
        (map-set audit-records parcel-id {
            parcel-identifier: parcel-id,
            harvested-volume: harvested-volume,
            completion-timestamp: submission-block,
            auditor-principal: tx-sender,
            compliance-score: compliance-score,
            report-uri: report-uri
        })

        ;; Mark parcel as harvested
        (map-set parcel-registry parcel-id (merge parcel-info {
            is-harvested: true
        }))

        (ok true)
    ))

;; Claim proportional harvest revenue based on token ownership
(define-public (claim-harvest-revenue (parcel-id uint))
    (let ((parcel-info (unwrap! (map-get? parcel-registry parcel-id) ERR-PARCEL-NOT-FOUND))
          (audit-info (unwrap! (map-get? audit-records parcel-id) ERR-PARCEL-NOT-FOUND))
          (holder-balance (get-token-balance tx-sender parcel-id))
          (total-supply (get total-token-supply parcel-info)))
        
        ;; Verify harvest completed
        (asserts! (get is-harvested parcel-info) ERR-HARVEST-NOT-READY)
        
        ;; Verify holder has tokens
        (asserts! (> holder-balance u0) ERR-INSUFFICIENT-BALANCE)

        ;; Calculate proportional revenue share
        (let ((holder-percentage (* holder-balance percentage-multiplier))
              (total-shares (* total-supply percentage-multiplier))
              (ownership-fraction (/ holder-percentage total-shares))
              (total-revenue (* (get harvested-volume audit-info) (var-get timber-price-per-unit)))
              (claimant-share (/ (* total-revenue ownership-fraction) percentage-multiplier)))

            ;; Transfer revenue to token holder
            (try! (stx-transfer? claimant-share (as-contract tx-sender) tx-sender))

            ;; Burn claimed tokens
            (map-set ownership-ledger { 
                holder-principal: tx-sender, 
                parcel-identifier: parcel-id 
            } u0)

            (ok claimant-share)
        )
    ))

;; Add new authorized environmental auditor
(define-public (authorize-auditor (auditor-principal principal))
    (begin
        ;; Verify contract administrator
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Prevent self-authorization
        (asserts! (not (is-eq auditor-principal tx-sender)) ERR-INVALID-INPUT)
        
        ;; Add to whitelist
        (map-set auditor-whitelist auditor-principal true)
        (ok true)
    ))

;; Remove auditor authorization
(define-public (revoke-auditor (auditor-principal principal))
    (begin
        ;; Verify contract administrator
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Prevent self-revocation
        (asserts! (not (is-eq auditor-principal tx-sender)) ERR-INVALID-INPUT)
        
        ;; Remove from whitelist
        (map-set auditor-whitelist auditor-principal false)
        (ok true)
    ))

;; Suspend all platform operations in emergency
(define-public (pause-platform)
    (begin
        ;; Verify contract administrator
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Enable pause state
        (var-set platform-paused true)
        (ok true)
    ))

;; Resume normal platform operations
(define-public (unpause-platform)
    (begin
        ;; Verify contract administrator
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Disable pause state
        (var-set platform-paused false)
        (ok true)
    ))

;; Update base timber market price
(define-public (update-timber-price (new-price uint))
    (begin
        ;; Verify contract administrator
        (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate price is positive
        (asserts! (> new-price u0) ERR-INVALID-AMOUNT)
        
        ;; Update price
        (var-set timber-price-per-unit new-price)
        (ok true)
    ))

;; Update parcel metadata reference
(define-public (update-metadata (parcel-id uint) (new-metadata-uri (string-ascii 256)))
    (let ((parcel-info (unwrap! (map-get? parcel-registry parcel-id) ERR-PARCEL-NOT-FOUND)))
        ;; Verify parcel owner
        (asserts! (is-eq tx-sender (get owner-principal parcel-info)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate URI provided
        (asserts! (> (len new-metadata-uri) u0) ERR-INVALID-INPUT)

        ;; Update metadata
        (map-set parcel-registry parcel-id (merge parcel-info {
            metadata-uri: (some new-metadata-uri)
        }))

        (ok true)
    ))