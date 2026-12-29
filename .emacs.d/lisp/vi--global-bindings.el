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
Without a makefile, Typst uses its compiler directly.
Return the compilation buffer or, for Org export, the PDF file name."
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

(defun vi--matching-pdf-name ()
  "Return the expected PDF path for the current local file, if any."
  (when (and buffer-file-name (not (file-remote-p buffer-file-name)))
    (file-name-with-extension buffer-file-name "pdf")))

(defun vi-open-matching-pdf (pdf)
  "Open PDF with Dired's external viewer.
Interactively, use the PDF with the same base name as the visited file."
  (interactive (list (vi--matching-pdf-name)))
  (if (and pdf (file-regular-p pdf))
      (shell-command-do-open (list pdf))
    (message "No matching PDF found")))

(defun vi-compile-and-open-pdf ()
  "Run `vi-compile-buffer' and open the PDF on success."
  (interactive)
  (let* ((pdf (or (vi--matching-pdf-name)
                  (user-error "Not visiting a local file")))
         (result (vi-compile-buffer)))
    (if (bufferp result)
        (with-current-buffer result
          (letrec ((finish
                    (lambda (_buffer status)
                      (remove-hook 'compilation-finish-functions finish t)
                      (when (string-prefix-p "finished" status)
                        (vi-open-matching-pdf pdf)))))
            (add-hook 'compilation-finish-functions finish t t)))
      (vi-open-matching-pdf result))))

;; Fall through to the usual C-e binding when there is no matching PDF.
(define-key evil-normal-state-map (kbd "C-e")
  '(menu-item "" vi-open-matching-pdf
              :filter (lambda (cmd)
                        (let ((pdf (vi--matching-pdf-name)))
                          (and pdf (file-regular-p pdf) cmd)))))
(define-key evil-normal-state-map (kbd "C-S-e") #'vi-compile-and-open-pdf)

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
