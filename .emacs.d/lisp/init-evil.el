;;; -*- lexical-binding: t -*-

;; TODO: Help mode, Magit log mode, MagitPopup mode. 
(require 'vi--helpers)
(require 'ffap)

(defconst vi--ffap-location-regexp
  (rx ":" (group (+ (in "0-9"))) (opt ":" (group (+ (in "0-9")))))
  "Match a line number and optional column after a file name.")

(defun vi--ffap-path-bounds ()
  "Bound a possible path by quotes, tabs and the start of another path."
  (save-excursion
    (let ((here (point))
          (beg (line-beginning-position))
          (end (line-end-position)))
      (goto-char beg)
      (while (and (< (point) end)
                  (re-search-forward
                   (rx (or (any "`'\"\t")
                           (seq " " (group (opt (or "~" "." "..")) "/"))))
                   end t))
        (let ((next (or (match-beginning 1) (match-end 0))))
          (if (<= next here)
              (setq beg next)
            (setq end (match-beginning 0)))))
      (goto-char end)
      (skip-chars-backward " " beg)
      (cons beg (point)))))

(defun vi--ffap-local-file ()
  "Prefer a literal local file over FFAP's guesses across spaces."
  (when (and ffap-file-name-with-spaces (not (use-region-p))
             (natnump ffap-max-region-length) (not (ffap-url-at-point))
             (not (file-remote-p default-directory)))
    (pcase-let ((`(,beg . ,end) (vi--ffap-path-bounds)))
      (or (when (and (<= beg (point) end) (< (- end beg) ffap-max-region-length))
            (let ((file (string-trim-right (buffer-substring-no-properties beg end)
                                           vi--ffap-location-regexp)))
              (when (and (not (file-remote-p file)) (file-regular-p file))
                (setq ffap-string-at-point-region (list beg end))
                file)))
          ;; An install destination may not exist yet.  If FFAP joined
          ;; arguments, offer just the absolute path under point.
          (when (string-match-p (rx blank "/") (ffap-string-at-point))
            (let* ((ffap-file-name-with-spaces nil)
                   (word (ffap-string-at-point)))
              (and (string-prefix-p "/" word) (not (string-search ":" word))
                   word)))))))

(defun vi--find-file-at-point ()
  "Visit the file at point, following FILE:LINE or FILE:LINE:COLUMN."
  (interactive)
  (let* ((local (and (not current-prefix-arg) (vi--ffap-local-file)))
         (file (or local (and (not current-prefix-arg) (ffap-guesser)))))
    (if (and file (not (ffap-url-p file))
             (save-excursion
               ;; FFAP's filename bounds sometimes include the line number.
               (goto-char (cadr ffap-string-at-point-region))
               (skip-chars-forward ":0-9")
               (let ((end (point)))
                 (goto-char (car ffap-string-at-point-region))
                 (re-search-forward
                  (concat (regexp-quote (file-name-nondirectory file))
                          vi--ffap-location-regexp)
                  end t))))
        (let ((line (string-to-number (match-string 1)))
              (column (max 0 (1- (string-to-number (or (match-string 2) "1"))))))
          (find-file-at-point file)
          (let ((pos (save-restriction (widen) (evil-line-position line column))))
            (when (and widen-automatically (not (<= (point-min) pos (point-max))))
              (widen))
            (goto-char pos)))
      (if local
          (find-file-at-point (ffap-prompter local))
        (call-interactively #'find-file-at-point)))))

(defun vi--config-evil ()
  "Configure evil mode."

  (delete 'term-mode evil-insert-state-modes)

  ;; Use Emacs state in these modes.
  (dolist (mode '(dired-mode
                  term-mode
                  flycheck-error-list-mode))
    (add-to-list 'evil-emacs-state-modes mode))

  (delete 'term-mode evil-insert-state-modes)

  (dolist (mode-name '("grep-mode"
                       "gnus-browse-mode"))
    ;; Use visual state in these modes.
    (add-to-list 'evil-motion-state-modes (intern mode-name))
    ;; Despite the above, 'h' keeps calling describe-mode. Fix that:
    (add-hook (intern (concat mode-name "-hook"))
              (lambda () (local-set-key (kbd "h") 'evil-backward-char))))

  ;; Use insert state in these additional modes.
  (dolist (mode '(magit-log-edit-mode))
    (add-to-list 'evil-insert-state-modes mode))


  (evil-add-hjkl-bindings occur-mode-map 'emacs
    (kbd "/")       'evil-search-forward
    (kbd "n")       'evil-search-next
    (kbd "N")       'evil-search-previous
    (kbd "C-f")     'evil-scroll-down
    (kbd "C-u")     'evil-scroll-up
    (kbd "C-w C-w") 'other-window)

  ;; Browse search history with arrows, like Vim's / and ? prompts.
  ;; Search immediately so RET finishes instead of resuming isearch.
  (setq search-ring-update t)
  (define-key isearch-mode-map (kbd "<up>") #'isearch-ring-retreat)
  (define-key isearch-mode-map (kbd "<down>") #'isearch-ring-advance)

  ;; Global bindings.
  (evil-declare-abort-repeat #'vi--find-file-at-point)
  (define-key evil-normal-state-map "gf" #'vi--find-file-at-point)
  (evil-define-key 'normal global-map (kbd "C-f")  'evil-scroll-down)
  (evil-define-key 'normal global-map (kbd "C-u")  'evil-scroll-up)
  (evil-define-key 'normal global-map (kbd "z z")  'evil-write)
  (evil-define-key 'normal global-map (kbd "C-t")  'find-tag)
  (evil-define-key 'normal global-map (kbd "C-g")  'xref-find-references)
  (evil-define-key 'normal global-map (kbd "<f3>") 'xref-find-definitions)
  (evil-define-key 'insert global-map (kbd "C-u")  'backward-kill-line))


(defun vi--config-evil-leader ()
  "Configure evil leader mode."
  (evil-leader/set-leader "<SPC>")
  (evil-leader/set-key
    "w" 'evil-write
    "q" 'auto-fill-mode
    "e" 'evil-append-line
    "t" 'find-tag
    "y" 'fcp
    "k" 'bookmark-jump
    "a" 'bookmark-set
    "p" 'projectile-find-file
    "P" 'projectile-find-file-in-directory
    "rs" 'rm-eol-whitespace
    "re" '(lambda () (interactive) (load-file "~/.emacs.d/init.el"))
    "gs" 'magit-status
    "gl" 'magit-log-current
    "gd" 'magit-diff
    "gg" 'projectile-grep
    "bl" 'toggle-blame-mode
    "3" 'evil-search-word-backward
    "8" 'evil-search-word-forward
    ;; Window management.
    "h"  (balanced 'split-window-below)
    "l"  (balanced 'split-window-right)
    "0"  (balanced 'delete-window)
    "1"  'delete-other-windows
    "xw" 'rotate-windows
    "52" 'make-frame-command
    "50" 'safe-delete-frame
    "o"  'mode-line-other-buffer
    "xb" 'ido-switch-buffer
    "j"  'ido-switch-buffer))

(provide 'init-evil)
