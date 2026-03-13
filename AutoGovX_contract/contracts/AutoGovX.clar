;; title: AutoGovX
;; version: 1.0.0
;; summary: Self-executing governance framework for decentralized organizations
;; description: AutoGovX provides a self-executing decision framework for
;;   decentralized organizations and on-chain collectives. Members can create
;;   proposals, vote on them, and proposals that meet quorum and approval
;;   thresholds are automatically marked as executed.

;; ============================================================
;; CONSTANTS
;; ============================================================

;; Contract deployer is the initial admin
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ALREADY_MEMBER (err u101))
(define-constant ERR_NOT_MEMBER (err u102))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u103))
(define-constant ERR_PROPOSAL_EXPIRED (err u104))
(define-constant ERR_PROPOSAL_STILL_ACTIVE (err u105))
(define-constant ERR_ALREADY_VOTED (err u106))
(define-constant ERR_PROPOSAL_NOT_ACTIVE (err u107))
(define-constant ERR_INVALID_PARAMETER (err u108))
(define-constant ERR_QUORUM_NOT_MET (err u109))
(define-constant ERR_ALREADY_EXECUTED (err u110))
(define-constant ERR_PROPOSAL_REJECTED (err u111))
(define-constant ERR_CANNOT_REMOVE_SELF (err u112))

;; Proposal status values
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_EXECUTED u2)
(define-constant STATUS_REJECTED u3)
(define-constant STATUS_EXPIRED u4)

;; ============================================================
;; DATA VARIABLES
;; ============================================================

;; Governance parameters
(define-data-var proposal-count uint u0)
(define-data-var member-count uint u0)
(define-data-var voting-period uint u144)              ;; ~1 day in blocks
(define-data-var quorum-threshold uint u51)             ;; 51% of members must vote
(define-data-var approval-threshold uint u60)           ;; 60% of votes must be "for"

;; ============================================================
;; DATA MAPS
;; ============================================================

;; Membership registry
(define-map members
  principal
  {
    joined-at: uint,
    voting-power: uint,
    is-active: bool
  }
)

;; Proposal storage
(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 80),
    description: (string-ascii 256),
    status: uint,
    created-at: uint,
    expires-at: uint,
    votes-for: uint,
    votes-against: uint,
    total-voters: uint,
    executed-at: uint
  }
)

;; Track individual votes per proposal
(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool }
)

;; ============================================================
;; PRIVATE FUNCTIONS
;; ============================================================

;; Check if caller is contract owner
(define-private (is-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

;; Check if a principal is an active member
(define-private (is-active-member (who principal))
  (match (map-get? members who)
    member (get is-active member)
    false
  )
)

;; Calculate whether quorum has been met for a proposal
(define-private (quorum-met (total-voters uint))
  (let (
    (total-members (var-get member-count))
    (quorum (var-get quorum-threshold))
  )
    (if (is-eq total-members u0)
      false
      (>= (* total-voters u100) (* total-members quorum))
    )
  )
)

;; Calculate whether approval threshold has been met
(define-private (approval-met (v-for uint) (v-against uint))
  (let (
    (total (+ v-for v-against))
    (threshold (var-get approval-threshold))
  )
    (if (is-eq total u0)
      false
      (>= (* v-for u100) (* total threshold))
    )
  )
)

;; ============================================================
;; PUBLIC FUNCTIONS - MEMBERSHIP
;; ============================================================

;; Add a new member (owner only)
(define-public (add-member (new-member principal))
  (begin
    (asserts! (is-owner) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? members new-member)) ERR_ALREADY_MEMBER)
    (map-set members new-member {
      joined-at: stacks-block-height,
      voting-power: u1,
      is-active: true
    })
    (var-set member-count (+ (var-get member-count) u1))
    (ok true)
  )
)

;; Remove a member (owner only)
(define-public (remove-member (member principal))
  (begin
    (asserts! (is-owner) ERR_UNAUTHORIZED)
    (asserts! (is-active-member member) ERR_NOT_MEMBER)
    (asserts! (not (is-eq member CONTRACT_OWNER)) ERR_CANNOT_REMOVE_SELF)
    (map-set members member (merge
      (unwrap-panic (map-get? members member))
      { is-active: false }
    ))
    (var-set member-count (- (var-get member-count) u1))
    (ok true)
  )
)

;; Owner registers themselves as the first member
(define-public (initialize)
  (begin
    (asserts! (is-owner) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? members CONTRACT_OWNER)) ERR_ALREADY_MEMBER)
    (map-set members CONTRACT_OWNER {
      joined-at: stacks-block-height,
      voting-power: u1,
      is-active: true
    })
    (var-set member-count (+ (var-get member-count) u1))
    (ok true)
  )
)

;; ============================================================
;; PUBLIC FUNCTIONS - PROPOSALS
;; ============================================================

;; Create a new proposal (members only)
(define-public (create-proposal
    (title (string-ascii 80))
    (description (string-ascii 256))
  )
  (let (
    (id (+ (var-get proposal-count) u1))
    (expires (+ stacks-block-height (var-get voting-period)))
  )
    (asserts! (is-active-member tx-sender) ERR_NOT_MEMBER)
    (asserts! (> (len title) u0) ERR_INVALID_PARAMETER)
    (map-set proposals id {
      proposer: tx-sender,
      title: title,
      description: description,
      status: STATUS_ACTIVE,
      created-at: stacks-block-height,
      expires-at: expires,
      votes-for: u0,
      votes-against: u0,
      total-voters: u0,
      executed-at: u0
    })
    (var-set proposal-count id)
    (ok id)
  )
)

;; Cast a vote on an active proposal (members only)
(define-public (vote (proposal-id uint) (vote-for bool))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (current-status (get status proposal))
  )
    ;; Caller must be an active member
    (asserts! (is-active-member tx-sender) ERR_NOT_MEMBER)
    ;; Proposal must be active
    (asserts! (is-eq current-status STATUS_ACTIVE) ERR_PROPOSAL_NOT_ACTIVE)
    ;; Proposal must not be expired
    (asserts! (<= stacks-block-height (get expires-at proposal)) ERR_PROPOSAL_EXPIRED)
    ;; Member must not have already voted
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
      ERR_ALREADY_VOTED)

    ;; Record the vote
    (map-set votes
      { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote-for }
    )

    ;; Update vote tallies
    (map-set proposals proposal-id (merge proposal {
      votes-for: (if vote-for
        (+ (get votes-for proposal) u1)
        (get votes-for proposal)),
      votes-against: (if vote-for
        (get votes-against proposal)
        (+ (get votes-against proposal) u1)),
      total-voters: (+ (get total-voters proposal) u1)
    }))
    (ok true)
  )
)

;; Finalize a proposal after the voting period ends (anyone can call)
;; This is the "self-executing" mechanism - once conditions are met,
;; the proposal transitions automatically when triggered.
(define-public (finalize-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (v-for (get votes-for proposal))
    (v-against (get votes-against proposal))
    (total-voters (get total-voters proposal))
  )
    ;; Must still be active
    (asserts! (is-eq (get status proposal) STATUS_ACTIVE) ERR_ALREADY_EXECUTED)
    ;; Voting period must have ended
    (asserts! (> stacks-block-height (get expires-at proposal)) ERR_PROPOSAL_STILL_ACTIVE)

    ;; Determine outcome
    (if (and (quorum-met total-voters) (approval-met v-for v-against))
      ;; Passed - mark as executed
      (begin
        (map-set proposals proposal-id (merge proposal {
          status: STATUS_EXECUTED,
          executed-at: stacks-block-height
        }))
        (ok STATUS_EXECUTED)
      )
      ;; Failed - mark as rejected (or expired if no quorum)
      (begin
        (map-set proposals proposal-id (merge proposal {
          status: (if (quorum-met total-voters) STATUS_REJECTED STATUS_EXPIRED)
        }))
        (ok (if (quorum-met total-voters) STATUS_REJECTED STATUS_EXPIRED))
      )
    )
  )
)

;; ============================================================
;; PUBLIC FUNCTIONS - GOVERNANCE PARAMETERS (owner only)
;; ============================================================

;; Update the voting period (in blocks)
(define-public (set-voting-period (new-period uint))
  (begin
    (asserts! (is-owner) ERR_UNAUTHORIZED)
    (asserts! (> new-period u0) ERR_INVALID_PARAMETER)
    (var-set voting-period new-period)
    (ok true)
  )
)

;; Update the quorum threshold (percentage, 1-100)
(define-public (set-quorum-threshold (new-quorum uint))
  (begin
    (asserts! (is-owner) ERR_UNAUTHORIZED)
    (asserts! (and (> new-quorum u0) (<= new-quorum u100)) ERR_INVALID_PARAMETER)
    (var-set quorum-threshold new-quorum)
    (ok true)
  )
)

;; Update the approval threshold (percentage, 1-100)
(define-public (set-approval-threshold (new-threshold uint))
  (begin
    (asserts! (is-owner) ERR_UNAUTHORIZED)
    (asserts! (and (> new-threshold u0) (<= new-threshold u100)) ERR_INVALID_PARAMETER)
    (var-set approval-threshold new-threshold)
    (ok true)
  )
)

;; ============================================================
;; READ-ONLY FUNCTIONS
;; ============================================================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get member details
(define-read-only (get-member (who principal))
  (map-get? members who)
)

;; Check if a member has voted on a specific proposal
(define-read-only (has-voted (proposal-id uint) (who principal))
  (is-some (map-get? votes { proposal-id: proposal-id, voter: who }))
)

;; Get the vote cast by a member on a specific proposal
(define-read-only (get-vote (proposal-id uint) (who principal))
  (map-get? votes { proposal-id: proposal-id, voter: who })
)

;; Get total number of proposals
(define-read-only (get-proposal-count)
  (var-get proposal-count)
)

;; Get total number of active members
(define-read-only (get-member-count)
  (var-get member-count)
)

;; Get current governance parameters
(define-read-only (get-governance-params)
  {
    voting-period: (var-get voting-period),
    quorum-threshold: (var-get quorum-threshold),
    approval-threshold: (var-get approval-threshold)
  }
)

;; Check whether a proposal passed (convenience reader)
(define-read-only (is-proposal-executed (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal (is-eq (get status proposal) STATUS_EXECUTED)
    false
  )
)
