#lang racket/base

;; xexpr navigation helpers over Racket's xml collection — the small
;; set of questions the ODX walker asks of the parsed tree.

(require racket/list
         xml)

(provide xml->xexpr*
         xe-name
         xe-attr
         xe-children
         xe-find
         xe-find*
         xe-text)

;; Parse bytes to the root xexpr; #f on malformed XML (the caller
;; raises its own stable error with the cause).
(define (xml->xexpr* raw)
  (with-handlers ([exn:fail? (lambda (_e) #f)])
    (define doc (read-xml (open-input-bytes raw)))
    (xml->xexpr (document-element doc))))

;; Racket xml->xexpr shape: (name ((attr "val") ...) child ...) — the
;; attribute list is ALWAYS the second element (empty when none).
(define (xe-name e) (first e))

(define (xe-attr e key)
  (define attrs (and (pair? (cdr e)) (list? (cadr e)) (cadr e)))
  (define v (and attrs (assq key attrs)))
  (and v (second v)))

(define (xe-children e)
  (filter pair? (cddr e)))

;; First child element with the given name.
(define (xe-find e name)
  (findf (lambda (c) (eq? (xe-name c) name)) (xe-children e)))

;; All children with the given name.
(define (xe-find* e name)
  (filter (lambda (c) (eq? (xe-name c) name)) (xe-children e)))

;; Concatenated text content of an element (PCDATA children).
(define (xe-text e)
  (apply string-append
         (filter string? (cddr e))))
