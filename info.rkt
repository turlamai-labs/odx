#lang info

(define name "odx")

;; Family ODX package: the diagnostic database format layers (ISO 22901
;; ODX 2.x reading, later CDD probing) shared by the family's ECU tools.
;; The workbench (Canal) reads service directories from it; the flasher
;; (FlashPilot) migrates onto it in its own slice.

(define version "0.1")
(define collection 'multi)
(define deps '("base"))
(define build-deps '("rackunit-lib"))
(define pkg-desc "Pure-Racket ODX (ISO 22901 2.x) diagnostic database reader: diag layers, services, request/response parameter layouts with coded-const encoding")
(define pkg-authors '("turlamai"))
(define license 'AGPL-3.0)
