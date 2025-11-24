;; title: SettleFund
;; version: 1.0.0
;; summary: A secure protocol for managing and releasing tokenized legal settlement funds
;; description: On-chain management of settlement funds with court/arbitration finality controls

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SETTLEMENT-NOT-FOUND (err u101))
(define-constant ERR-SETTLEMENT-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-SETTLEMENT-NOT-FINALIZED (err u104))
(define-constant ERR-SETTLEMENT-ALREADY-FINALIZED (err u105))
(define-constant ERR-SETTLEMENT-ALREADY-RELEASED (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-INVALID-BENEFICIARY (err u108))
(define-constant ERR-SETTLEMENT-DISPUTED (err u109))
(define-constant ERR-CANNOT-CANCEL (err u110))

;; Settlement status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-FINALIZED u1)
(define-constant STATUS-RELEASED u2)
(define-constant STATUS-DISPUTED u3)
(define-constant STATUS-CANCELLED u4)

;; data vars
(define-data-var settlement-nonce uint u0)
(define-data-var total-funds-held uint u0)
(define-data-var authorized-arbitrator (optional principal) none)

;; data maps
(define-map settlements
    uint
    {
        creator: principal,
        beneficiary: principal,
        amount: uint,
        case-reference: (string-ascii 64),
        status: uint,
        created-at: uint,
        finalized-at: uint,
        released-at: uint,
        arbitrator: (optional principal)
    }
)

(define-map user-settlements principal (list 50 uint))

(define-map authorized-finalizers principal bool)

;; public functions

;; Create a new settlement fund
(define-public (create-settlement
    (beneficiary principal)
    (amount uint)
    (case-reference (string-ascii 64)))
    (let
        (
            (settlement-id (var-get settlement-nonce))
            (current-block stacks-block-height)
        )
        ;; Validate inputs
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq beneficiary tx-sender)) ERR-INVALID-BENEFICIARY)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Create settlement record
        (map-set settlements settlement-id
            {
                creator: tx-sender,
                beneficiary: beneficiary,
                amount: amount,
                case-reference: case-reference,
                status: STATUS-PENDING,
                created-at: current-block,
                finalized-at: u0,
                released-at: u0,
                arbitrator: none
            }
        )

        ;; Update user settlements list
        (match (map-get? user-settlements tx-sender)
            existing-list (map-set user-settlements tx-sender (unwrap! (as-max-len? (append existing-list settlement-id) u50) ERR-INVALID-AMOUNT))
            (map-set user-settlements tx-sender (list settlement-id))
        )

        ;; Update counters
        (var-set settlement-nonce (+ settlement-id u1))
        (var-set total-funds-held (+ (var-get total-funds-held) amount))

        (ok settlement-id)
    )
)

;; Finalize a settlement (court/arbitration approval)
(define-public (finalize-settlement (settlement-id uint))
    (let
        (
            (settlement (unwrap! (map-get? settlements settlement-id) ERR-SETTLEMENT-NOT-FOUND))
            (current-block stacks-block-height)
        )
        ;; Only creator, contract owner, or authorized finalizer can finalize
        (asserts! (or
            (is-eq tx-sender (get creator settlement))
            (is-eq tx-sender CONTRACT-OWNER)
            (default-to false (map-get? authorized-finalizers tx-sender))
        ) ERR-NOT-AUTHORIZED)

        ;; Check settlement is pending
        (asserts! (is-eq (get status settlement) STATUS-PENDING) ERR-SETTLEMENT-ALREADY-FINALIZED)

        ;; Update settlement status
        (map-set settlements settlement-id
            (merge settlement {
                status: STATUS-FINALIZED,
                finalized-at: current-block
            })
        )

        (ok true)
    )
)

;; Release funds to beneficiary after finalization
(define-public (release-funds (settlement-id uint))
    (let
        (
            (settlement (unwrap! (map-get? settlements settlement-id) ERR-SETTLEMENT-NOT-FOUND))
            (amount (get amount settlement))
            (beneficiary (get beneficiary settlement))
            (current-block stacks-block-height)
        )
        ;; Only creator, contract owner, or authorized finalizer can release
        (asserts! (or
            (is-eq tx-sender (get creator settlement))
            (is-eq tx-sender CONTRACT-OWNER)
            (default-to false (map-get? authorized-finalizers tx-sender))
        ) ERR-NOT-AUTHORIZED)

        ;; Check settlement is finalized
        (asserts! (is-eq (get status settlement) STATUS-FINALIZED) ERR-SETTLEMENT-NOT-FINALIZED)

        ;; Transfer funds to beneficiary
        (try! (as-contract (stx-transfer? amount tx-sender beneficiary)))

        ;; Update settlement status
        (map-set settlements settlement-id
            (merge settlement {
                status: STATUS-RELEASED,
                released-at: current-block
            })
        )

        ;; Update total funds held
        (var-set total-funds-held (- (var-get total-funds-held) amount))

        (ok true)
    )
)

;; Dispute a settlement
(define-public (dispute-settlement (settlement-id uint))
    (let
        (
            (settlement (unwrap! (map-get? settlements settlement-id) ERR-SETTLEMENT-NOT-FOUND))
        )
        ;; Only creator or beneficiary can dispute
        (asserts! (or
            (is-eq tx-sender (get creator settlement))
            (is-eq tx-sender (get beneficiary settlement))
        ) ERR-NOT-AUTHORIZED)

        ;; Can only dispute pending settlements
        (asserts! (is-eq (get status settlement) STATUS-PENDING) ERR-SETTLEMENT-ALREADY-FINALIZED)

        ;; Update settlement status
        (map-set settlements settlement-id
            (merge settlement {
                status: STATUS-DISPUTED
            })
        )

        (ok true)
    )
)

;; Resolve a disputed settlement (only by contract owner or authorized arbitrator)
(define-public (resolve-dispute (settlement-id uint) (release-to-beneficiary bool))
    (let
        (
            (settlement (unwrap! (map-get? settlements settlement-id) ERR-SETTLEMENT-NOT-FOUND))
            (amount (get amount settlement))
            (current-block stacks-block-height)
        )
        ;; Only contract owner or authorized arbitrator can resolve
        (asserts! (or
            (is-eq tx-sender CONTRACT-OWNER)
            (is-eq (some tx-sender) (var-get authorized-arbitrator))
        ) ERR-NOT-AUTHORIZED)

        ;; Must be in disputed status
        (asserts! (is-eq (get status settlement) STATUS-DISPUTED) ERR-SETTLEMENT-NOT-FINALIZED)

        (if release-to-beneficiary
            ;; Release to beneficiary
            (begin
                (try! (as-contract (stx-transfer? amount tx-sender (get beneficiary settlement))))
                (map-set settlements settlement-id
                    (merge settlement {
                        status: STATUS-RELEASED,
                        finalized-at: current-block,
                        released-at: current-block,
                        arbitrator: (some tx-sender)
                    })
                )
            )
            ;; Refund to creator
            (begin
                (try! (as-contract (stx-transfer? amount tx-sender (get creator settlement))))
                (map-set settlements settlement-id
                    (merge settlement {
                        status: STATUS-CANCELLED,
                        finalized-at: current-block,
                        arbitrator: (some tx-sender)
                    })
                )
            )
        )

        ;; Update total funds held
        (var-set total-funds-held (- (var-get total-funds-held) amount))

        (ok true)
    )
)

;; Cancel a pending settlement and refund creator
(define-public (cancel-settlement (settlement-id uint))
    (let
        (
            (settlement (unwrap! (map-get? settlements settlement-id) ERR-SETTLEMENT-NOT-FOUND))
            (amount (get amount settlement))
        )
        ;; Only creator can cancel
        (asserts! (is-eq tx-sender (get creator settlement)) ERR-NOT-AUTHORIZED)

        ;; Can only cancel pending settlements
        (asserts! (is-eq (get status settlement) STATUS-PENDING) ERR-CANNOT-CANCEL)

        ;; Refund creator
        (try! (as-contract (stx-transfer? amount tx-sender (get creator settlement))))

        ;; Update settlement status
        (map-set settlements settlement-id
            (merge settlement {
                status: STATUS-CANCELLED
            })
        )

        ;; Update total funds held
        (var-set total-funds-held (- (var-get total-funds-held) amount))

        (ok true)
    )
)

;; Add an authorized finalizer (only contract owner)
(define-public (add-authorized-finalizer (finalizer principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-set authorized-finalizers finalizer true)
        (ok true)
    )
)

;; Remove an authorized finalizer (only contract owner)
(define-public (remove-authorized-finalizer (finalizer principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-delete authorized-finalizers finalizer)
        (ok true)
    )
)

;; Set authorized arbitrator (only contract owner)
(define-public (set-arbitrator (arbitrator principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set authorized-arbitrator (some arbitrator))
        (ok true)
    )
)

;; read only functions

;; Get settlement details
(define-read-only (get-settlement (settlement-id uint))
    (map-get? settlements settlement-id)
)

;; Get settlement status
(define-read-only (get-settlement-status (settlement-id uint))
    (match (map-get? settlements settlement-id)
        settlement (ok (get status settlement))
        ERR-SETTLEMENT-NOT-FOUND
    )
)

;; Get user's settlements
(define-read-only (get-user-settlements (user principal))
    (default-to (list) (map-get? user-settlements user))
)

;; Get total funds held in contract
(define-read-only (get-total-funds-held)
    (var-get total-funds-held)
)

;; Get current settlement nonce
(define-read-only (get-settlement-count)
    (var-get settlement-nonce)
)

;; Check if principal is authorized finalizer
(define-read-only (is-authorized-finalizer (finalizer principal))
    (default-to false (map-get? authorized-finalizers finalizer))
)

;; Get authorized arbitrator
(define-read-only (get-arbitrator)
    (var-get authorized-arbitrator)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

;; Check if settlement can be released
(define-read-only (can-release (settlement-id uint))
    (match (map-get? settlements settlement-id)
        settlement (ok (is-eq (get status settlement) STATUS-FINALIZED))
        ERR-SETTLEMENT-NOT-FOUND
    )
)

;; private functions
;;

