;; Title: BitCarbon - Bitcoin-Anchored Carbon Credit Registry
;;
;; Summary: A decentralized protocol leveraging Bitcoin's immutability through 
;;          Stacks to create verifiable, tradeable carbon sequestration credits 
;;          backed by satellite-monitored environmental restoration initiatives.
;;
;; Description: BitCarbon transforms ecological impact into programmable digital 
;;              assets secured by Bitcoin finality. Land stewards register 
;;              geographically-bounded restoration projects that undergo oracle 
;;              verification to mint carbon credits representing real CO2 
;;              sequestration. An integrated insurance mechanism protects 
;;              stakeholders against environmental reversals (wildfires, 
;;              deforestation), while Bitcoin settlement ensures transparent, 
;;              censorship-resistant tracking of global carbon markets. Each 
;;              credit represents verifiable environmental value, creating a 
;;              bridge between regenerative finance and Bitcoin security.

;; TRAITS

(define-trait oracle-trait
  (
    (verify-sequestration (uint uint) (response uint uint))
    (report-reversal (uint uint) (response bool uint))
  )
)

;; TOKEN DEFINITIONS

(define-fungible-token carbon-credit)

;; CONSTANTS - SYSTEM PARAMETERS

(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PROJECT_NOT_FOUND (err u101))
(define-constant ERR_PROJECT_ALREADY_EXISTS (err u102))
(define-constant ERR_INSUFFICIENT_CREDITS (err u103))
(define-constant ERR_INVALID_AMOUNT (err u104))
(define-constant ERR_PROJECT_NOT_ACTIVE (err u105))
(define-constant ERR_ORACLE_NOT_AUTHORIZED (err u106))
(define-constant ERR_INSUFFICIENT_INSURANCE (err u107))
(define-constant ERR_REVERSAL_ALREADY_CLAIMED (err u108))
(define-constant ERR_INVALID_COORDINATES (err u109))
(define-constant ERR_TRANSFER_FAILED (err u110))

;; Protocol parameters
(define-constant MIN_PROJECT_SIZE u1000)          ;; Minimum 1000 square meters
(define-constant INSURANCE_RATE u10)              ;; 10% insurance coverage rate
(define-constant CREDITS_PER_TON u1000000)        ;; 1 million micro-credits per ton CO2

;; DATA VARIABLES - GLOBAL STATE

(define-data-var contract-admin principal CONTRACT_OWNER)
(define-data-var next-project-id uint u1)
(define-data-var total-credits-minted uint u0)
(define-data-var total-insurance-pool uint u0)

;; DATA MAPS - STORAGE STRUCTURES

;; Project registry with geographic and verification data
(define-map projects
  uint
  {
    owner: principal,
    lat-min: int,
    lat-max: int,
    lon-min: int,
    lon-max: int,
    area: uint,                                    ;; Square meters
    project-type: (string-ascii 50),               ;; e.g., "forest", "wetland", "grassland"
    status: (string-ascii 20),                     ;; "active", "paused", "terminated"
    credits-minted: uint,
    last-verification: uint,                       ;; Block height
    insurance-covered: uint
  }
)

;; Authorized oracles for verification
(define-map authorized-oracles principal bool)

;; Project-specific credit ownership tracking
(define-map project-credits
  { project-id: uint, owner: principal }
  uint
)

;; Insurance pool per project
(define-map insurance-pool
  uint
  {
    total-stx: uint,
    coverage-amount: uint,
    contributors: (list 100 principal),
    reversal-claimed: bool
  }
)

;; Reversal event records
(define-map reversal-events
  uint
  {
    block-height: uint,
    credits-lost: uint,
    verified-by: principal,
    compensation-paid: uint
  }
)

;; User balance tracking
(define-map user-balances principal uint)

;; PUBLIC FUNCTIONS - PROJECT MANAGEMENT

;; Register a new carbon sequestration project
;; @param lat-min: Minimum latitude (scaled by 1M for precision)
;; @param lat-max: Maximum latitude (scaled by 1M for precision)
;; @param lon-min: Minimum longitude (scaled by 1M for precision)
;; @param lon-max: Maximum longitude (scaled by 1M for precision)
;; @param area: Project area in square meters
;; @param project-type: Type of ecosystem (forest, wetland, etc.)
;; @returns: Project ID on success
(define-public (register-project 
    (lat-min int) 
    (lat-max int) 
    (lon-min int) 
    (lon-max int) 
    (area uint) 
    (project-type (string-ascii 50)))
  (let (
    (project-id (var-get next-project-id))
  )
    ;; Validate geographic coordinates
    (asserts! (and (< lat-min lat-max) (< lon-min lon-max)) ERR_INVALID_COORDINATES)
    (asserts! (>= area MIN_PROJECT_SIZE) ERR_INVALID_AMOUNT)
    
    ;; Create project entry
    (map-set projects project-id {
      owner: tx-sender,
      lat-min: lat-min,
      lat-max: lat-max,
      lon-min: lon-min,
      lon-max: lon-max,
      area: area,
      project-type: project-type,
      status: "active",
      credits-minted: u0,
      last-verification: stacks-block-height,
      insurance-covered: u0
    })
    
    ;; Initialize project credits for owner
    (map-set project-credits { project-id: project-id, owner: tx-sender } u0)
    
    ;; Increment project counter
    (var-set next-project-id (+ project-id u1))
    
    (print { 
      event: "project-registered", 
      project-id: project-id, 
      owner: tx-sender,
      area: area,
      type: project-type
    })
    (ok project-id)
  )
)

;; Update project status (active, paused, terminated)
;; @param project-id: The project identifier
;; @param new-status: New status string
;; @returns: Success boolean
(define-public (update-project-status (project-id uint) (new-status (string-ascii 20)))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
  )
    ;; Only project owner or admin can update status
    (asserts! (or (is-eq tx-sender (get owner project)) 
                  (is-eq tx-sender (var-get contract-admin))) ERR_UNAUTHORIZED)
    
    ;; Update project status
    (map-set projects project-id (merge project { status: new-status }))
    
    (print { 
      event: "project-status-updated", 
      project-id: project-id, 
      status: new-status 
    })
    (ok true)
  )
)

;; PUBLIC FUNCTIONS - CREDIT OPERATIONS

;; Oracle-verified carbon credit minting
;; @param project-id: The project to mint credits for
;; @param carbon-tons: Amount of CO2 sequestered in tons
;; @returns: Amount of credits minted
(define-public (verify-and-mint (project-id uint) (carbon-tons uint))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
    (credits-to-mint (* carbon-tons CREDITS_PER_TON))
  )
    ;; Verify oracle authorization
    (asserts! (default-to false (map-get? authorized-oracles tx-sender)) ERR_ORACLE_NOT_AUTHORIZED)
    
    ;; Verify project is active
    (asserts! (is-eq (get status project) "active") ERR_PROJECT_NOT_ACTIVE)
    (asserts! (> carbon-tons u0) ERR_INVALID_AMOUNT)
    
    ;; Mint carbon credits to project owner
    (try! (ft-mint? carbon-credit credits-to-mint (get owner project)))
    
    ;; Update project metadata
    (map-set projects project-id (merge project {
      credits-minted: (+ (get credits-minted project) credits-to-mint),
      last-verification: stacks-block-height
    }))
    
    ;; Update user balance
    (map-set user-balances (get owner project) 
      (+ (default-to u0 (map-get? user-balances (get owner project))) credits-to-mint))
    
    ;; Update project-specific credits
    (map-set project-credits { project-id: project-id, owner: (get owner project) }
      (+ (default-to u0 (map-get? project-credits { project-id: project-id, owner: (get owner project) }))
         credits-to-mint))
    
    ;; Update global counter
    (var-set total-credits-minted (+ (var-get total-credits-minted) credits-to-mint))
    
    (print { 
      event: "credits-minted", 
      project-id: project-id, 
      amount: credits-to-mint, 
      tons: carbon-tons,
      owner: (get owner project)
    })
    (ok credits-to-mint)
  )
)

;; Transfer carbon credits between principals
;; @param amount: Number of credits to transfer
;; @param recipient: Recipient principal
;; @returns: Success boolean
(define-public (transfer-credits (amount uint) (recipient principal))
  (let (
    (sender-balance (default-to u0 (map-get? user-balances tx-sender)))
  )
    (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_CREDITS)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Execute fungible token transfer
    (try! (ft-transfer? carbon-credit amount tx-sender recipient))
    
    ;; Update balance tracking
    (map-set user-balances tx-sender (- sender-balance amount))
    (map-set user-balances recipient 
      (+ (default-to u0 (map-get? user-balances recipient)) amount))
    
    (print { 
      event: "credits-transferred", 
      from: tx-sender, 
      to: recipient, 
      amount: amount 
    })
    (ok true)
  )
)

;; PUBLIC FUNCTIONS - INSURANCE MANAGEMENT

;; Contribute STX to project insurance pool
;; @param project-id: Project to insure
;; @param stx-amount: Amount of STX to contribute
;; @returns: Success boolean
(define-public (contribute-to-insurance (project-id uint) (stx-amount uint))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
    (current-pool (default-to 
      { total-stx: u0, coverage-amount: u0, contributors: (list), reversal-claimed: false }
      (map-get? insurance-pool project-id)))
  )
    (asserts! (> stx-amount u0) ERR_INVALID_AMOUNT)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? stx-amount tx-sender (as-contract tx-sender)))
    
    ;; Update insurance pool
    (map-set insurance-pool project-id {
      total-stx: (+ (get total-stx current-pool) stx-amount),
      coverage-amount: (+ (get coverage-amount current-pool) (* stx-amount INSURANCE_RATE)),
      contributors: (unwrap! (as-max-len? (append (get contributors current-pool) tx-sender) u100) ERR_INVALID_AMOUNT),
      reversal-claimed: (get reversal-claimed current-pool)
    })
    
    ;; Update project insurance coverage
    (map-set projects project-id (merge project {
      insurance-covered: (+ (get insurance-covered project) (* stx-amount INSURANCE_RATE))
    }))
    
    ;; Update global insurance pool
    (var-set total-insurance-pool (+ (var-get total-insurance-pool) stx-amount))
    
    (print { 
      event: "insurance-contribution", 
      project-id: project-id, 
      contributor: tx-sender, 
      amount: stx-amount 
    })
    (ok true)
  )
)

;; Report carbon reversal event (fire, deforestation, etc.)
;; @param project-id: Affected project
;; @param carbon-tons-lost: Amount of CO2 re-released
;; @returns: Compensation amount paid
(define-public (report-reversal (project-id uint) (carbon-tons-lost uint))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
    (pool (unwrap! (map-get? insurance-pool project-id) ERR_INSUFFICIENT_INSURANCE))
    (credits-lost (* carbon-tons-lost CREDITS_PER_TON))
    (compensation-amount (/ (* credits-lost (get coverage-amount pool)) (get credits-minted project)))
  )
    ;; Verify oracle authorization
    (asserts! (default-to false (map-get? authorized-oracles tx-sender)) ERR_ORACLE_NOT_AUTHORIZED)
    
    ;; Verify reversal not already claimed
    (asserts! (not (get reversal-claimed pool)) ERR_REVERSAL_ALREADY_CLAIMED)
    
    ;; Verify sufficient insurance coverage
    (asserts! (>= (get coverage-amount pool) compensation-amount) ERR_INSUFFICIENT_INSURANCE)
    
    ;; Burn credits from circulation if owner holds them
    (and (>= (ft-get-balance carbon-credit (get owner project)) credits-lost)
         (try! (ft-burn? carbon-credit credits-lost (get owner project))))
    
    ;; Mark reversal as claimed
    (map-set insurance-pool project-id (merge pool { reversal-claimed: true }))
    
    ;; Record reversal event
    (map-set reversal-events project-id {
      block-height: stacks-block-height,
      credits-lost: credits-lost,
      verified-by: tx-sender,
      compensation-paid: compensation-amount
    })
    
    ;; Pay compensation from insurance pool
    (and (> compensation-amount u0)
         (try! (as-contract (stx-transfer? compensation-amount tx-sender (get owner project)))))
    
    (print { 
      event: "reversal-reported", 
      project-id: project-id, 
      credits-lost: credits-lost, 
      compensation: compensation-amount,
      verified-by: tx-sender
    })
    (ok compensation-amount)
  )
)

;; PUBLIC FUNCTIONS - ADMIN OPERATIONS

;; Authorize an oracle for verification duties
;; @param oracle: Principal to authorize
;; @returns: Success boolean
(define-public (authorize-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (map-set authorized-oracles oracle true)
    (print { event: "oracle-authorized", oracle: oracle })
    (ok true)
  )
)

;; Revoke oracle authorization
;; @param oracle: Principal to revoke
;; @returns: Success boolean
(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (map-delete authorized-oracles oracle)
    (print { event: "oracle-revoked", oracle: oracle })
    (ok true)
  )
)

;; READ-ONLY FUNCTIONS - DATA QUERIES

;; Retrieve complete project details
;; @param project-id: Project identifier
;; @returns: Project data or none
(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

;; Get user's total carbon credit balance
;; @param user: Principal to query
;; @returns: Credit balance
(define-read-only (get-user-balance (user principal))
  (default-to u0 (map-get? user-balances user))
)

;; Get project-specific credits for an owner
;; @param project-id: Project identifier
;; @param owner: Principal to query
;; @returns: Credit amount
(define-read-only (get-project-credits (project-id uint) (owner principal))
  (default-to u0 (map-get? project-credits { project-id: project-id, owner: owner }))
)

;; Get insurance pool details for a project
;; @param project-id: Project identifier
;; @returns: Insurance pool data or none
(define-read-only (get-insurance-pool (project-id uint))
  (map-get? insurance-pool project-id)
)

;; Get reversal event details
;; @param project-id: Project identifier
;; @returns: Reversal event data or none
(define-read-only (get-reversal-event (project-id uint))
  (map-get? reversal-events project-id)
)

;; Check if a principal is an authorized oracle
;; @param oracle: Principal to check
;; @returns: Authorization status
(define-read-only (is-oracle-authorized (oracle principal))
  (default-to false (map-get? authorized-oracles oracle))
)

;; Get total credits minted across all projects
;; @returns: Total credit count
(define-read-only (get-total-credits-minted)
  (var-get total-credits-minted)
)

;; Get total value in insurance pools
;; @returns: Total STX in insurance
(define-read-only (get-total-insurance-pool)
  (var-get total-insurance-pool)
)

;; Get next available project ID
;; @returns: Next project ID
(define-read-only (get-next-project-id)
  (var-get next-project-id)
)

;; Get comprehensive contract statistics
;; @returns: Stats object with key metrics
(define-read-only (get-contract-stats)
  {
    total-projects: (- (var-get next-project-id) u1),
    total-credits-minted: (var-get total-credits-minted),
    total-insurance-pool: (var-get total-insurance-pool),
    contract-admin: (var-get contract-admin)
  }
)

;; PRIVATE FUNCTIONS - INTERNAL HELPERS

;; Calculate risk-adjusted insurance premium
;; @param project-id: Project to calculate for
;; @param base-amount: Base premium amount
;; @returns: Adjusted premium
(define-private (calculate-insurance-premium (project-id uint) (base-amount uint))
  (let (
    (project (unwrap! (map-get? projects project-id) u0))
    (risk-multiplier (if (is-eq (get project-type project) "forest") u12 u8))
  )
    (/ (* base-amount risk-multiplier) u10)
  )
)

;; Validate geographic coordinate bounds
;; @param lat-min: Minimum latitude
;; @param lat-max: Maximum latitude
;; @param lon-min: Minimum longitude
;; @param lon-max: Maximum longitude
;; @returns: Validation result
(define-private (validate-coordinates (lat-min int) (lat-max int) (lon-min int) (lon-max int))
  (and
    (and (>= lat-min -90000000) (<= lat-max 90000000))
    (and (>= lon-min -180000000) (<= lon-max 180000000))
    (< lat-min lat-max)
    (< lon-min lon-max)
  )
)

;; Calculate approximate area from coordinate bounds
;; @param lat-min: Minimum latitude
;; @param lat-max: Maximum latitude
;; @param lon-min: Minimum longitude
;; @param lon-max: Maximum longitude
;; @returns: Approximate area in square meters
(define-private (calculate-area (lat-min int) (lat-max int) (lon-min int) (lon-max int))
  (let (
    (lat-diff (to-uint (- lat-max lat-min)))
    (lon-diff (to-uint (- lon-max lon-min)))
  )
    ;; Simplified calculation without Earth curvature adjustment
    (/ (* lat-diff lon-diff) u1000000)
  )
)