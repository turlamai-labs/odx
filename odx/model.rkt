#lang racket/base

;; The ODX data model — the honest subset this package reads. Anything
;; the walker does not understand is COUNTED with a first sample at the
;; db level (the LDF/ASC import discipline: never silently dropped).

(provide (struct-out odx-param)
         (struct-out odx-message)
         (struct-out odx-layer)
         (struct-out odx-db)
         odx-db-summary)

;; One parameter of a request/response layout: name, semantic
;; ('id | 'data | 'subfunction | 'coded-const | ...), byte position,
;; bit length, and — for coded constants — the fixed byte value.
;; dynamic?: #t for VALUE/RESERVED params (the caller fills them).
(struct odx-param (name semantic byte-position bit-length
                        coded-value dynamic?)
  #:transparent)

;; A REQUEST or RESPONSE definition: id (ODX ID), short name, params
;; ordered by byte position.
(struct odx-message (id short-name params) #:transparent)

;; One diag layer (BASE-VARIANT or ECU-VARIANT): id, short name, kind,
;; services as (list (list service-short-name request-ref response-ref
;; semantic) ...), and the message tables by id.
(struct odx-layer (id short-name kind services messages) #:transparent)

;; The whole file: model version, containers (by short name), layers,
;; plus the unread accounting (count + first sample).
(struct odx-db (odx-version layers skipped first-skipped) #:transparent)

;; The UI/MCP summary face.
(define (odx-db-summary db)
  (hasheq 'version (odx-db-odx-version db)
          'layers (length (odx-db-layers db))
          'services (apply + (map (lambda (l)
                                    (length (odx-layer-services l)))
                                  (odx-db-layers db)))
          'skipped (odx-db-skipped db)))
