;;; -*- lexical-binding: t -*-

(require 'compile)
(require 'seq)

(defun vi-rename-visited-file ()
  "Rename the current file, prefilling its full name for editing."
  (interactive)
  (if buffer-file-name
      (rename-visited-file
       (read-file-name "Rename visited file to: "
                       (file-name-directory buffer-file-name)
                       buffer-file-name nil
                       (file-name-nondirectory buffer-file-name)))
    (call-interactively #'rename-visited-file)))

(defun vi--document-compile-command (file)
  "Return a PDF build command for document FILE, or nil."
  (when (member (file-name-extension file) '("md" "markdown" "txt" "typ"))
    (let ((make-root
           (locate-dominating-file
            file
            (lambda (directory)
              (seq-some (lambda (name)
                          (file-regular-p (expand-file-name name directory)))
                        '("GNUmakefile" "makefile" "Makefile"))))))
      (cond
       (make-root
        (format "make -C %s %s"
                (shell-quote-argument
                 (file-local-name (directory-file-name make-root)))
                (shell-quote-argument
                 (concat (file-name-sans-extension
                          (file-relative-name file make-root))
                         ".pdf"))))
       ((equal (file-name-extension file) "typ")
        (concat "typst compile --diagnostic-format short -- "
                (shell-quote-argument (file-name-nondirectory file))))))))

(defun vi-compile-buffer ()
  "Build the current document's PDF or recompile the current project.
Markdown, text and Typst documents use the nearest ancestor makefile.
Without a makefile, Typst uses its compiler directly."
  (interactive)
  (let ((command (and buffer-file-name
                      (vi--document-compile-command buffer-file-name))))
    (cond
     (command
      (let* ((default-directory (file-name-directory buffer-file-name))
             (compilation-directory default-directory)
             (compile-command command))
        (recompile)))
     ((derived-mode-p 'org-mode) (org-latex-export-to-pdf))
     (t (recompile)))))

(global-set-key (kbd "C-c q") 'auto-fill-mode)
(global-set-key (kbd "C-;") 'comment-line)
(global-set-key (kbd "C-x C-j") 'dired-jump)
(global-set-key (kbd "<f2>") #'vi-rename-visited-file)
(global-set-key (kbd "<f4>") #'osl-capture)
(global-set-key (kbd "<f6>") 'flyspell-buffer)
(global-set-key (kbd "<f7>") #'vi-compile-buffer)
(global-set-key (kbd "<f8>") 'kill-current-buffer)
(global-set-key (kbd "<f9>") 'kill-current-buffer)

;;; ------------------------------------------------------------
;;; Esc quits (http://stackoverflow.com/a/10166400/2104472)
(defun minibuffer-keyboard-quit ()
  "Abort recursive edit.
In Delete Selection mode, if the mark is active, just deactivate it;
then it takes a second \\[keyboard-quit] to abort the minibuffer."
  (interactive)
  (if (and delete-selection-mode transient-mark-mode mark-active)
      (setq deactivate-mark  t)
    (when (get-buffer "*Completions*") (delete-windows-on "*Completions*"))
    (abort-recursive-edit)))
(define-key evil-normal-state-map [escape] 'keyboard-quit)
(define-key evil-visual-state-map [escape] 'keyboard-quit)
(define-key minibuffer-local-map [escape] 'minibuffer-keyboard-quit)
(define-key minibuffer-local-ns-map [escape] 'minibuffer-keyboard-quit)
(define-key minibuffer-local-completion-map [escape] 'minibuffer-keyboard-quit)
(define-key minibuffer-local-must-match-map [escape] 'minibuffer-keyboard-quit)
(define-key minibuffer-local-isearch-map [escape] 'minibuffer-keyboard-quit)


(defun toggle-theme ()
  "Toggle between solarized-dark and solarized-light themes."
  (interactive)
  (if (eq (car custom-enabled-themes) 'solarized-dark)
      (load-theme 'solarized-light t)
    (load-theme 'solarized-dark t)))

(global-set-key (kbd "<f12>") 'toggle-theme)


(provide 'vi--global-bindings)
