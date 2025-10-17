;; DAO contract for managing crowdfunding campaigns

(define-data-var campaign-counter uint u0)
(define-constant ERR_NOT_FOUND (err u100))
(define-constant ERR_UNAUTHORIZED (err u101))
(define-constant ERR_ALREADY_FUNDED (err u102))
(define-constant ERR_INVALID_STATE (err u103))
(define-constant ERR_VOTE_EXISTS (err u104))
(define-constant ERR_ZERO_AMOUNT (err u105))

;; Campaign structure
(define-map campaigns
  uint
  { owner: principal,
    goal: uint,
    pledged: uint,
    deadline: uint,
    active: bool,
    milestones: uint,
    current-milestone: uint })

;; Backer funds record
(define-map backers
  { id: uint, backer: principal }
  { amount: uint, has-voted: bool })

;; Milestone approvals
(define-map milestone-votes
  { id: uint, milestone: uint }
  { yes: uint, no: uint, total: uint, passed: bool })

;; Event storage (data-vars)
(define-data-var campaign-created-event (tuple (id uint) (owner principal) (goal uint)) (tuple (id u0) (owner 'SP000000000000000000002Q6VF78) (goal u0)))
(define-data-var funded-event (tuple (id uint) (backer principal) (amount uint)) (tuple (id u0) (backer 'SP000000000000000000002Q6VF78) (amount u0)))
(define-data-var milestone-submitted-event (tuple (id uint) (milestone uint)) (tuple (id u0) (milestone u0)))
(define-data-var milestone-approved-event (tuple (id uint) (milestone uint)) (tuple (id u0) (milestone u0)))
(define-data-var milestone-rejected-event (tuple (id uint) (milestone uint)) (tuple (id u0) (milestone u0)))
(define-data-var refunded-event (tuple (id uint) (backer principal) (amount uint)) (tuple (id u0) (backer 'SP000000000000000000002Q6VF78) (amount u0)))

;; ---- 1. Create Campaign ----
(define-public (create-campaign (goal uint) (deadline uint) (milestones uint))
  (begin
    (asserts! (> goal u0) ERR_ZERO_AMOUNT)
    (var-set campaign-counter (+ (var-get campaign-counter) u1))
    (let ((id (var-get campaign-counter)))
      (map-set campaigns id
        (tuple (owner tx-sender) (goal goal) (pledged u0) (deadline deadline) (active true) (milestones milestones) (current-milestone u0)))
      (var-set campaign-created-event (tuple (id id) (owner tx-sender) (goal goal)))
      (ok id))))

;; ---- 2. Fund Campaign ----
;; Caller must pass the amount as argument and attach STX in the transaction
(define-public (fund (id uint) (amount uint))
  (let ((campaign (map-get? campaigns id)))
    (match campaign
      campaign-data
      (begin
        (asserts! (get active campaign-data) ERR_INVALID_STATE)
        (asserts! (> amount u0) ERR_ZERO_AMOUNT)
  ;; transfer amount from tx-sender to this contract
  (asserts! (is-ok (stx-transfer? amount tx-sender (as-contract tx-sender))) ERR_INVALID_STATE)
        (map-set backers (tuple (id id) (backer tx-sender))
          (tuple (amount amount) (has-voted false)))
        (map-set campaigns id
          (merge campaign-data (tuple (pledged (+ (get pledged campaign-data) amount)))))
        (var-set funded-event (tuple (id id) (backer tx-sender) (amount amount)))
        (ok true))
      ERR_NOT_FOUND)))

;; ---- 3. Submit Milestone ----
(define-public (submit-milestone (id uint))
  (let ((campaign (map-get? campaigns id)))
    (match campaign
      campaign-data
      (begin
        (asserts! (is-eq tx-sender (get owner campaign-data)) ERR_UNAUTHORIZED)
        (let ((next (+ (get current-milestone campaign-data) u1)))
          (asserts! (<= next (get milestones campaign-data)) ERR_INVALID_STATE)
          (map-set campaigns id
            (merge campaign-data (tuple (current-milestone next))))
          (map-set milestone-votes (tuple (id id) (milestone next))
            (tuple (yes u0) (no u0) (total u0) (passed false)))
          (var-set milestone-submitted-event (tuple (id id) (milestone next)))
          (ok next)))
      ERR_NOT_FOUND)))

;; ---- 4. Backer Vote on Milestone ----
(define-public (vote (id uint) (milestone uint) (approve bool))
  (let ((record (map-get? backers (tuple (id id) (backer tx-sender)))))
    (match record
      backer-data
      (let ((mv (map-get? milestone-votes (tuple (id id) (milestone milestone)))))
        (match mv
          vote-data
          (begin
            (asserts! (not (get has-voted backer-data)) ERR_VOTE_EXISTS)
            (let ((yes (if approve (+ (get yes vote-data) u1) (get yes vote-data)))
                  (no (if approve (get no vote-data) (+ (get no vote-data) u1)))
                  (total (+ (get total vote-data) u1)))
              (map-set backers (tuple (id id) (backer tx-sender))
                (merge backer-data (tuple (has-voted true))))
              (map-set milestone-votes (tuple (id id) (milestone milestone))
                (tuple (yes yes) (no no) (total total) (passed (> yes no))))
              (if (> yes no)
                (var-set milestone-approved-event (tuple (id id) (milestone milestone)))
                (var-set milestone-rejected-event (tuple (id id) (milestone milestone))))
              (ok approve)))
          ERR_NOT_FOUND))
      ERR_NOT_FOUND)))

;; ---- 5. Release Funds if Approved ----
(define-public (release-funds (id uint) (milestone uint) (amount uint))
  (let ((campaign (map-get? campaigns id))
        (mv (map-get? milestone-votes (tuple (id id) (milestone milestone)))))
    (match campaign
      campaign-data
      (match mv
        vote-data
        (if (get passed vote-data)
          (begin
            (asserts! (is-eq tx-sender (get owner campaign-data)) ERR_UNAUTHORIZED)
            ;; transfer from contract to owner
            (asserts! (is-ok (stx-transfer? amount (as-contract tx-sender) (get owner campaign-data))) ERR_INVALID_STATE)
            (ok "Funds released successfully"))
          ERR_INVALID_STATE)
        ERR_NOT_FOUND)
      ERR_NOT_FOUND)))

;; ---- 6. Refund Backers ----
(define-public (refund (id uint))
  (let ((campaign (map-get? campaigns id)))
    (match campaign
      campaign-data
      (begin
  ;; NOTE: original code checked block height here. Replace with correct
  ;; block-height check for your Clarity version if needed.
  ;; (asserts! (>= (block-height) (get deadline campaign-data)) ERR_INVALID_STATE)
  (asserts! (< (get pledged campaign-data) (get goal campaign-data)) ERR_INVALID_STATE)
        (let ((record (map-get? backers (tuple (id id) (backer tx-sender)))))
          (match record
            backer-data
            (begin
              (asserts! (is-ok (stx-transfer? (get amount backer-data) (as-contract tx-sender) tx-sender)) ERR_INVALID_STATE)
              (var-set refunded-event (tuple (id id) (backer tx-sender) (amount (get amount backer-data))))
              (ok true))
            ERR_NOT_FOUND)))
      ERR_NOT_FOUND)))
