;; title: ConsensusRank
;; version: 1.0.0
;; summary: Consensus participant reputation oracle measuring uptime, penalty events, and network participation
;; description: A reputation oracle for consensus participants with stake-weighted scoring for security assessment

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-participant-not-found (err u101))
(define-constant err-invalid-uptime (err u102))
(define-constant err-invalid-stake (err u103))
(define-constant err-already-registered (err u104))
(define-constant err-not-registered (err u105))

;; Scoring weights (in basis points, 10000 = 100%)
(define-constant uptime-weight u4000)      ;; 40% weight
(define-constant penalty-weight u3000)     ;; 30% weight
(define-constant participation-weight u3000) ;; 30% weight

;; data vars
(define-data-var total-participants uint u0)
(define-data-var minimum-stake uint u1000000) ;; Minimum stake in microSTX

;; data maps
(define-map participants
  principal
  {
    stake: uint,
    uptime-percentage: uint,  ;; 0-10000 (0-100%)
    penalty-count: uint,
    participation-count: uint,
    total-epochs: uint,
    reputation-score: uint,   ;; 0-10000 (0-100%)
    is-active: bool,
    last-update-block: uint
  }
)

(define-map participant-history
  { participant: principal, epoch: uint }
  {
    uptime: uint,
    penalties: uint,
    participations: uint,
    stake-snapshot: uint
  }
)

;; private functions

;; Calculate reputation score based on uptime, penalties, and participation
(define-private (calculate-reputation-score (uptime uint) (penalties uint) (participations uint) (total-epochs uint))
  (let
    (
      ;; Uptime component (0-10000)
      (uptime-score uptime)

      ;; Penalty component (inverted - fewer penalties = higher score)
      ;; Max penalty score when 0 penalties, decreases as penalties increase
      (penalty-score
        (if (> total-epochs u0)
          (let ((penalty-rate (/ (* penalties u10000) total-epochs)))
            (if (>= penalty-rate u10000)
              u0
              (- u10000 penalty-rate)))
          u10000))

      ;; Participation component (higher participation = higher score)
      (participation-score
        (if (> total-epochs u0)
          (let ((participation-rate (/ (* participations u10000) total-epochs)))
            (if (> participation-rate u10000)
              u10000
              participation-rate))
          u0))

      ;; Weighted average
      (weighted-score
        (/ (+
             (* uptime-score uptime-weight)
             (* penalty-score penalty-weight)
             (* participation-score participation-weight))
           u10000))
    )
    weighted-score
  )
)

;; Calculate stake-weighted score
(define-private (calculate-stake-weighted-score (reputation uint) (stake uint))
  (let
    (
      (min-stake (var-get minimum-stake))
      ;; Stake multiplier: 1x at minimum stake, scales up to 2x at 10x minimum stake
      (stake-multiplier
        (if (>= stake (* min-stake u10))
          u20000  ;; 2x multiplier
          (+ u10000 (/ (* (- stake min-stake) u10000) (* min-stake u9)))))
    )
    ;; Apply stake multiplier to reputation score
    (/ (* reputation stake-multiplier) u10000)
  )
)

;; public functions

;; Register a new participant
(define-public (register-participant (stake uint))
  (let
    (
      (participant tx-sender)
    )
    (asserts! (>= stake (var-get minimum-stake)) err-invalid-stake)
    (asserts! (is-none (map-get? participants participant)) err-already-registered)

    (map-set participants participant
      {
        stake: stake,
        uptime-percentage: u0,
        penalty-count: u0,
        participation-count: u0,
        total-epochs: u0,
        reputation-score: u0,
        is-active: true,
        last-update-block: stacks-block-height
      })

    (var-set total-participants (+ (var-get total-participants) u1))
    (ok true)
  )
)

;; Update participant stake
(define-public (update-stake (new-stake uint))
  (let
    (
      (participant tx-sender)
      (participant-data (unwrap! (map-get? participants participant) err-not-registered))
    )
    (asserts! (>= new-stake (var-get minimum-stake)) err-invalid-stake)

    (map-set participants participant
      (merge participant-data {
        stake: new-stake,
        last-update-block: stacks-block-height
      }))

    (ok true)
  )
)

;; Update participant metrics (called by oracle or authorized party)
(define-public (update-metrics (participant principal) (uptime uint) (add-penalty bool) (add-participation bool))
  (let
    (
      (participant-data (unwrap! (map-get? participants participant) err-participant-not-found))
      (current-penalties (get penalty-count participant-data))
      (current-participations (get participation-count participant-data))
      (current-epochs (get total-epochs participant-data))
      (new-epochs (+ current-epochs u1))
      (new-penalties (if add-penalty (+ current-penalties u1) current-penalties))
      (new-participations (if add-participation (+ current-participations u1) current-participations))
    )
    ;; Only contract owner can update metrics
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= uptime u10000) err-invalid-uptime)

    ;; Calculate new reputation score
    (let
      (
        (base-reputation (calculate-reputation-score uptime new-penalties new-participations new-epochs))
        (stake-weighted-reputation (calculate-stake-weighted-score base-reputation (get stake participant-data)))
      )

      ;; Store historical snapshot
      (map-set participant-history
        { participant: participant, epoch: new-epochs }
        {
          uptime: uptime,
          penalties: new-penalties,
          participations: new-participations,
          stake-snapshot: (get stake participant-data)
        })

      ;; Update participant data
      (map-set participants participant
        (merge participant-data {
          uptime-percentage: uptime,
          penalty-count: new-penalties,
          participation-count: new-participations,
          total-epochs: new-epochs,
          reputation-score: stake-weighted-reputation,
          last-update-block: stacks-block-height
        }))

      (ok stake-weighted-reputation)
    )
  )
)

;; Deactivate a participant
(define-public (deactivate-participant (participant principal))
  (let
    (
      (participant-data (unwrap! (map-get? participants participant) err-participant-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (map-set participants participant
      (merge participant-data {
        is-active: false,
        last-update-block: stacks-block-height
      }))

    (ok true)
  )
)

;; Reactivate a participant
(define-public (reactivate-participant (participant principal))
  (let
    (
      (participant-data (unwrap! (map-get? participants participant) err-participant-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)

    (map-set participants participant
      (merge participant-data {
        is-active: true,
        last-update-block: stacks-block-height
      }))

    (ok true)
  )
)

;; Update minimum stake requirement
(define-public (set-minimum-stake (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set minimum-stake new-minimum)
    (ok true)
  )
)

;; read only functions

;; Get participant data
(define-read-only (get-participant (participant principal))
  (ok (map-get? participants participant))
)

;; Get participant reputation score
(define-read-only (get-reputation (participant principal))
  (ok (get reputation-score (default-to
    {
      stake: u0,
      uptime-percentage: u0,
      penalty-count: u0,
      participation-count: u0,
      total-epochs: u0,
      reputation-score: u0,
      is-active: false,
      last-update-block: u0
    }
    (map-get? participants participant))))
)

;; Get participant history for a specific epoch
(define-read-only (get-participant-epoch-data (participant principal) (epoch uint))
  (ok (map-get? participant-history { participant: participant, epoch: epoch }))
)

;; Check if participant is active
(define-read-only (is-participant-active (participant principal))
  (ok (get is-active (default-to
    {
      stake: u0,
      uptime-percentage: u0,
      penalty-count: u0,
      participation-count: u0,
      total-epochs: u0,
      reputation-score: u0,
      is-active: false,
      last-update-block: u0
    }
    (map-get? participants participant))))
)

;; Get total number of registered participants
(define-read-only (get-total-participants)
  (ok (var-get total-participants))
)

;; Get minimum stake requirement
(define-read-only (get-minimum-stake)
  (ok (var-get minimum-stake))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)
