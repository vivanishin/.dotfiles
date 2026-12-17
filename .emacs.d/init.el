;; -*- lexical-binding: t -*-
(require 'package)
(setq package-archives
 '(("melpa" . "https://raw.githubusercontent.com/d12frosted/elpa-mirror/master/melpa/")
   ("org"   . "https://raw.githubusercontent.com/d12frosted/elpa-mirror/master/org/")
   ("gnu"   . "https://raw.githubusercontent.com/d12frosted/elpa-mirror/master/gnu/")))
(setq url-proxy-services nil)

(add-to-list 'load-path (expand-file-name "lisp" user-emacs-directory))
(package-initialize)
(let ((ac (expand-file-name "archives/melpa/archive-contents" package-user-dir)))
  (when (or (not (file-exists-p ac))
            (> (float-time (time-subtract (current-time)
                                           (file-attribute-modification-time
                                            (file-attributes ac))))
               (* 60 60 24)))
    (package-refresh-contents)))

(unless (package-installed-p 'use-package)
  (package-install 'use-package))

(use-package auto-package-update
  :ensure t
  :config
  (setq auto-package-update-delete-old-versions t
        auto-package-update-interval 4))

(require 'server)

(when (and window-system
           (not (server-running-p))
           ;; KDE restores Emacs via ~/.config/ksmserverrc with
           ;; --smid=...,--no-splash,--chdir=... option flags; strip them.
           ;; Secondary instances have some non-options that will still be left
           ;; after the stripping e.g. `emacs -f gnus`, `emacs foo.c`.
           (cl-every (lambda (a) (string-prefix-p "-" a))
                     (cdr command-line-args)))
  (message "This is the main instance (%d). Starting emacs server." (emacs-pid))
  (server-start)
  (auto-package-update-maybe)
  (desktop-save-mode)
  (setq desktop-auto-save-timeout (* 60 20)))

;;; ------------------------------------------------------------
;;; Language, encoding, locale...
(define-coding-system-alias 'UTF-8 'utf-8)

;;; ------------------------------------------------------------
;;; Per-hostname custom settings (Customize interface output).
(setq custom-file (expand-file-name "custom.el"
                    (expand-file-name (system-name)
                      "~/.config/hostname")))
(load custom-file 'noerror)

;;; ------------------------------------------------------------
;;; Theme
(use-package solarized-theme
  :ensure t)

(use-package htmlize
  :ensure t)

(when window-system
 (require 'solarized)
 (load-theme 'solarized-dark t) ;wombat; misterioso; wheatgrass
 (let* ((families (font-family-list))
        (family (seq-find (lambda (name) (member name families))
                          '("Inconsolata LGC Nerd Font Mono"
                            "Inconsolata LGC"))))
   (when family
     (add-to-list 'default-frame-alist
                  (cons 'font (concat family " 11")))))
 (setq x-pointer-shape x-pointer-arrow))

(menu-bar-mode -1)
(tool-bar-mode -1)
(scroll-bar-mode -1)
(blink-cursor-mode -1)
(set-face-bold-p 'bold nil)

;; Vim-like scrolling.
(setq scroll-step 1)
(setq scroll-margin 1)
(setq scroll-conservatively 9999) ; Never recenter point.

(setq-default fill-column 80)
(auto-fill-mode)

;; Let Evil's gf recognize file paths containing spaces.
(setq ffap-file-name-with-spaces t)

;;; ------------------------------------------------------------
;;; Window management.
(require 'vi--windows)

;;; ------------------------------------------------------------
;;; Packages.
(use-package default-text-scale
  :ensure t
  :config
  :bind (("C-M-=" . default-text-scale-increase)
         ("C-M--" . default-text-scale-decrease)))

(use-package recentf
  :ensure t
  :config
  (recentf-mode 1)
  :bind (("C-x f" . recentf-open-files)))

(use-package image+
  :ensure t)

(use-package highlight
  :ensure t)

(use-package python-mode
  :ensure t)

(use-package nasm-mode
  :ensure t)

(use-package ido
  :ensure t
  :config
  (ido-mode 1))

(use-package which-key
  :ensure t)

(require 'dired)
(define-key dired-mode-map (kbd "SPC") 'dired-up-directory)
(add-hook 'dired-mode-hook 'turn-on-gnus-dired-mode)
(add-hook 'dired-mode-hook 'dired-hide-details-mode)

(use-package magit
  :config
  (progn
    (setq evil-collection-magit-want-horizontal-movement t)
    (setq git-commit-summary-max-length 50)
    (add-hook 'magit-revision-mode-hook 'bug-reference-mode)
    (add-hook 'git-commit-mode-hook
              (lambda () (set-fill-column 72)))
    (with-eval-after-load 'magit-pull
      (transient-suffix-put 'magit-pull "-A" :level 1)))
  :ensure t)

(use-package projectile
  :ensure t
  :config
  (setq projectile-enable-caching t
        projectile-use-git-grep t)
  (defvar vi-projectile-watch-directories
    '("/mnt/co/notes/" "/mnt/co/work/")
    "Directories whose local projects get filesystem cache updates.")
  (defun vi-projectile-watch-project-p (project _files)
    "Return non-nil when PROJECT is inside a watched directory."
    (and (not (file-remote-p project))
         (seq-some (lambda (directory)
                     (file-in-directory-p project directory))
                   vi-projectile-watch-directories)))
  (advice-add 'projectile--maybe-watch-project :before-while
              #'vi-projectile-watch-project-p)
  (setopt projectile-auto-update-cache-with-watches t)
  (add-to-list 'projectile-globally-ignored-directories ".vscode")
  (add-hook 'prog-mode-hook 'projectile-mode))

(require 'vlad-util)

(use-package eglot
  :ensure t
  :hook ((python-mode . eglot-ensure))
  :config
  (add-to-list 'eglot-server-programs
               '((python-mode python-ts-mode) . ("pylsp")))
  (setq-default eglot-workspace-configuration
                '((:pylsp
                   . (:plugins
                      (:pycodestyle (:enabled :json-false)
                       :pyflakes (:enabled :json-false)
                       :mccabe (:enabled :json-false)
                       :flake8 (:enabled t)
                       :black (:enabled t)
                       :isort (:enabled :json-false)
                       :autopep8 (:enabled :json-false)
                       :rope_autoimport (:enabled t))))))
  (add-to-list 'eglot-server-programs
               '(typst-ts-mode . ("tinymist"))
               '((c++-mode c-mode)
                 .
                 (lambda (arg)
                   (let ((os-release "/etc/os-release"))
                     (cond ((and
                             (file-exists-p os-release)
                             (string-match-p
                              "Ubuntu"
                              (car (read-lines os-release))))
                            '("clangd-14" "--background-index"))
                           (t '("clangd")))))))

  (with-eval-after-load 'eglot
    (evil-define-key 'normal eglot-mode-map
      (kbd "=") #'eglot-format)))

(use-package clang-format
  :ensure t)

;; [[osl:329]]
(use-package pdf-tools
  :ensure t
  :defer t
  :custom (pdf-view-midnight-invert nil)
  :hook ((pdf-view-mode . pdf-view-themed-minor-mode)
         (pdf-view-mode . pdf-isearch-minor-mode))
  :init (pdf-loader-install t t)
  :config
  (defun my/pdf-refresh-theme (theme)
    "Refresh open PDFs that follow the Emacs theme."
    ;; Enabling a theme also reapplies the special `user' theme.
    (unless (eq theme 'user)
      (dolist (buffer (buffer-list))
        (with-current-buffer buffer
          (when (and pdf-view-themed-minor-mode
                     (not pdf-view-midnight-minor-mode))
            (pdf-view-refresh-themed-buffer t))))))
  (add-hook 'enable-theme-functions #'my/pdf-refresh-theme)

  (defvar-local my/gnus-pdf-temp-file nil
    "Temporary file owned by this Gnus attachment buffer.")
  (put 'my/gnus-pdf-temp-file 'permanent-local t)
  (defun my/pdf-open-in-zathura ()
    "Open this PDF in Zathura at the current page."
    (interactive)
    (pdf-util-assert-pdf-buffer)
    (let* ((file (pdf-view-buffer-file-name))
           (input (when (or (equal file my/gnus-pdf-temp-file)
                            (not (equal file buffer-file-name)))
                    file))
           (default-directory (file-name-directory file)))
      ;; Pass temporary copies on stdin so closing the buffer cannot remove
      ;; the file before Zathura opens it.
      (call-process "zathura" input 0 nil
                    "--page" (number-to-string (pdf-view-current-page))
                    "--" (if input "-" file))))
  (keymap-set pdf-view-mode-map "E" #'my/pdf-open-in-zathura)
  (with-eval-after-load 'evil
    (evil-define-key 'normal pdf-view-mode-map "E" #'my/pdf-open-in-zathura)))

(with-eval-after-load 'gnus-art
  (defun my/gnus-pdf-at-point ()
    (let ((handle (get-text-property (point) 'gnus-data)))
      (and (equal (mm-handle-media-type handle) "application/pdf") handle)))

  (defun my/gnus-open-attachment ()
    "Open a PDF using the regular file viewer, or press the MIME button."
    (interactive)
    (if-let* ((handle (my/gnus-pdf-at-point)))
        (let* ((file (make-temp-file "gnus-pdf-" nil ".pdf"))
               (cleanup (lambda () (delete-file file))))
          (add-hook 'kill-emacs-hook cleanup)
          (mm-save-part-to-file handle file)
          (let ((enable-local-variables nil))
            (find-file-read-only file))
          (setq-local my/gnus-pdf-temp-file file)
          (add-hook 'kill-buffer-hook
                    (lambda ()
                      (funcall cleanup)
                      (remove-hook 'kill-emacs-hook cleanup))
                    nil t)
          (when-let* ((name (mm-handle-filename handle)))
            (rename-buffer (file-name-nondirectory name) t)))
      (call-interactively #'gnus-article-press-button)))

  (defun my/gnus-open-attachment-externally ()
    "Open a PDF in Zathura, or use the usual Gnus action for E."
    (interactive)
    (if-let* ((handle (my/gnus-pdf-at-point)))
        (mm-display-external handle "zathura -- %s")
      (call-interactively #'gnus-mime-view-part-internally)))

  (keymap-set gnus-mime-button-map "RET" #'my/gnus-open-attachment)
  (keymap-set gnus-mime-button-map "E" #'my/gnus-open-attachment-externally))

(use-package grep-a-lot
  :ensure t
  :config
  (grep-a-lot-setup-keys))

(use-package yaml-mode
  :mode "\\.yml\\'"
  :ensure t
  :config
  (modify-syntax-entry ?_ "w" yaml-mode-syntax-table))

(use-package markdown-mode
  :preface
  (defun my/insert-current-date ()
    "Insert the current date as YYYY-MM-DD followed by the English weekday."
    (interactive)
    (let ((system-time-locale "C"))
      (insert (format-time-string "%Y-%m-%d %a"))))
  :ensure t
  :mode ("\\.md\\'" . gfm-mode)
  :bind (:map markdown-mode-map
              ("C-c ." . my/insert-current-date)))

(use-package jq-mode
  :mode "\\.jq\\'"
  :ensure t)

(use-package typst-ts-mode
  :vc (:url "https://codeberg.org/meow_king/typst-ts-mode"
       :rev :newest)
  :mode ("\\.typ\\'" . typst-ts-mode)
  :config
  (add-to-list 'treesit-language-source-alist
               '(typst "https://github.com/uben0/tree-sitter-typst"))
  (modify-syntax-entry ?_ "w" typst-ts-syntax-table)
  (modify-syntax-entry ?- "w" typst-ts-syntax-table)
  (unless (treesit-language-available-p 'typst)
    (treesit-install-language-grammar 'typst)))

(use-package evil
  :ensure t

  :init
  (setq evil-want-keybinding nil)
  (setq evil-undo-system 'undo-redo)

  :config
  (evil-set-undo-system evil-undo-system)

  (use-package evil-collection
    :ensure t
    :config
    (evil-collection-init))

  (use-package evil-leader
    :ensure t
    :config
    (progn
      (require 'init-evil)
      (global-evil-leader-mode)
      (vi--config-evil-leader)))

  (add-hook 'evil-mode-hook 'vi--config-evil)

  (use-package evil-search-highlight-persist
    :ensure t
    :config
    (global-evil-search-highlight-persist)
    (evil-define-key 'normal global-map (kbd "C-l") 'evil-search-highlight-persist-remove-all))

  (use-package evil-surround
    :ensure t
    :config
    (global-evil-surround-mode 1))

  (evil-mode 1))


;;; ------------------------------------------------------------
;;; Build with make. https://emacswiki.org/emacs/CompileCommand#toc5
(require 'cl)

(defun* get-closest-pathname (&optional (file "Makefile"))
  "Determine the pathname of the first instance of FILE starting from
the current directory towards root.  This may not do the correct thing
in presence of links. If it does not find FILE, then it shall return
the name of FILE in the current directory, suitable for creation"
  (let ((root (expand-file-name "/")))
    (expand-file-name file
                      (cl-loop
                       for d = default-directory then (expand-file-name ".." d)
                       if (file-exists-p (expand-file-name file d))
                       return d
                       if (equal d root)
                       return nil))))

(require 'compile)
(add-hook 'c++-mode-hook
          (lambda ()
            (set (make-local-variable 'compile-command)
                 (format "make -f %s" (get-closest-pathname)))))

;;; ------------------------------------------------------------
;;; Giule Scheme debugging.
;; (require 'guile-interaction-mode)
;(require 'gds)

;(add-to-list 'load-path "~/.emacs.d/static_packages/")
;
;;____________________________________________________________
;; Make the keys work with russian layout
;(require 'my-misc) ;; 'requires' are idempotent, you know
;(reverse-input-method "russian-computer")

(setq browse-url-browser-function 'browse-url-xdg-open)
(setq tramp-default-method "scp")
(setq enable-remote-dir-locals t)
(setq column-number-mode t)
(setq calendar-week-start-day 1)  ; TODO customize this variable instead?
(setq initial-scratch-message nil)
(setq-default indent-tabs-mode nil)
(setq-default c-default-style "linux")
(setq-default comment-multi-line t)
(setq-default comment-style 'extra-line)
(c-set-offset 'case-label '+)
(c-set-offset 'access-label -1)
(c-set-offset 'innamespace 0)
(c-set-offset 'inline-open 0)

;; Treat underscore as a part of a word in C and C++ modes.
(require 'cc-mode)
(require 'python-mode)
(require 'tex-mode)
(require 'make-mode)
;; Comes from cmake package (arch). TODO: require conditionally.
(require 'cmake-mode)
;; (require 'gn-mode)
;; (require 'llvm-mode)
;; (require 'tablegen-mode)
(require 'perl-mode)
(modify-syntax-entry ?_ "w" c-mode-syntax-table)
(modify-syntax-entry ?_ "w" c++-mode-syntax-table)
(modify-syntax-entry ?_ "w" makefile-mode-syntax-table)
(modify-syntax-entry ?_ "w" cmake-mode-syntax-table)
(modify-syntax-entry ?_ "w" python-mode-syntax-table)
(modify-syntax-entry ?_ "w" perl-mode-syntax-table)
(with-eval-after-load 'asm-mode
  (modify-syntax-entry ?_ "w" asm-mode-syntax-table))
(with-eval-after-load 'llvm
  (modify-syntax-entry ?_ "w" llvm-mode-syntax-table))
(with-eval-after-load 'org
  (modify-syntax-entry ?_ "w" org-mode-syntax-table))

(add-hook 'sh-mode-hook
          (lambda () (modify-syntax-entry ?_ "w" sh-mode-syntax-table)))

(add-hook 'scheme-mode-hook
          (lambda () (modify-syntax-entry ?- "w"scheme-mode-syntax-table)))

;; Treat the dash symbol as a part of a word in emacs lisp.
(modify-syntax-entry ?- "w" emacs-lisp-mode-syntax-table)
(modify-syntax-entry ?- "w" tex-mode-syntax-table)

(dolist (char '(?- ?_))
  (add-hook 'magit-revision-mode-hook
            `(lambda () (modify-syntax-entry ,char "w" magit-revision-mode-syntax-table))))

(modify-syntax-entry ?- "w" makefile-mode-syntax-table)


(when (or
       (equal (system-name) "archbook")
       (equal (system-name) "vlad-optiplex")
       (equal (system-name) "cachepad")
       (equal (system-name) "mikes"))
  (require 'init-gnus))

;;; ------------------------------------------------------------
;;; WoMan: handle groff's .de1 macro-definition request.
;; rst2man (docutils) uses `.de1' for its INDENT/UNINDENT macros; WoMan
;; only knows `.de', so it prints the macro body as literal text.
(with-eval-after-load 'woman
  (defun my/woman-fix-de1 (from to)
    "Treat groff `.de1' as `.de' between FROM and TO."
    (save-excursion
      (goto-char from)
      (while (re-search-forward "^\\.de1\\([ \t]+\\)" to t)
        (replace-match (concat ".de" (match-string 1)) t t))))
  (advice-add 'woman-pre-process-region :before #'my/woman-fix-de1))

;;; ------------------------------------------------------------
;;; The rest of my key mappings. Makes sense to put it after all package loads.
(require 'osl)
(require 'vi--global-bindings)
(require 'vi--org-mode)


;;; ------------------------------------------------------------
;;; Keep all backup files in one place.
(setq backup-directory-alist '(("." . "~/.emacs.d/backup"))
  backup-by-copying t    ; Don't delink hardlinks
  version-control t      ; Use version numbers on backups
  delete-old-versions t  ; Automatically delete excess backups
  kept-new-versions 20   ; how many of the newest versions to keep
  kept-old-versions 5    ; and how many of the old
  )

(put 'narrow-to-region 'disabled nil)
