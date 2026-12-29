;;; my-gnus-export.el --- Export folders or selected messages to mbox  -*- lexical-binding: t; -*-

(require 'gnus-group)
(require 'nnimap)

;; Group mode can start before Gnus has loaded its first summary.
(defvar gnus-newsgroup-processable)
(defvar gnus-fetch-old-headers)
(declare-function gnus-summary-work-articles "gnus-sum" (n))
(declare-function gnus-fetch-headers "gnus-sum")

(defun my/gnus-export--imap-ids (group method)
  "List actual UIDs in GROUP on METHOD, including read messages."
  ;; Neither the unread count nor the span of UIDs is the folder size.
  (unless (and (gnus-check-server method)
               (nnimap-change-group (gnus-group-short-name group)
                                    (cadr method) nil t))
    (user-error "Cannot open %s" group))
  (with-current-buffer (nnimap-buffer)
    (let* ((reply (nnimap-command "UID SEARCH ALL"))
           (ids (assoc "SEARCH" (cdr reply))))
      (unless (and (car reply) ids)
        (user-error "Cannot list messages in %s" group))
      (mapcar #'string-to-number (cdr ids)))))

(defun my/gnus-export--header-ids (group)
  "Get article numbers for a non-IMAP GROUP without opening a summary."
  (require 'gnus-sum)
  (let* ((range (or (gnus-activate-group group)
                    (user-error "Cannot open %s" group)))
         (first (max 1 (car range)))
         (gnus-newsgroup-name group)
         (gnus-fetch-old-headers nil)
         (gnus-headers-retrieved-by nil))
    (when (<= first (cdr range))
      (mapcar #'mail-header-number
              (gnus-fetch-headers (number-sequence first (cdr range))
                                  nil t (make-hash-table :test #'equal))))))

(defun my/gnus-export--group-ids (group)
  "Return the message numbers to export from GROUP, oldest first."
  (let* ((method (gnus-find-method-for-group group))
         (ids (if (eq (car method) 'nnimap)
                  (my/gnus-export--imap-ids group method)
                (my/gnus-export--header-ids group)))
         (total (length ids))
         (limit 50))
    (when (zerop total)
      (user-error "No messages in %s" group))
    (setq ids (sort ids #'<))
    (if (<= total limit)
        ids
      (let* ((prompt (format "Export how many recent messages (1–%d)? " total))
             (n (read-number prompt limit)))
        (unless (and (integerp n) (<= 1 n total))
          (user-error "Enter a whole number from 1 to %d" total))
        (last ids n)))))

(defun my/gnus-export--selection ()
  "Use the active summary region, or only the # marks if there is no region."
  (cond
   ((use-region-p)
    (let ((gnus-summary-buffer (current-buffer)))
      (gnus-summary-work-articles nil)))
   (gnus-newsgroup-processable (reverse gnus-newsgroup-processable))
   (t (user-error "Select a region or mark messages with # first"))))

(defun my/gnus-export--write (group ids file)
  "Write just IDS from GROUP to a new mbox FILE."
  (when (file-exists-p file)
    (user-error "Choose a new file, %s already exists" file))
  ;; Keep partial exports private and publish only a complete mailbox.
  (let ((tmp (make-nearby-temp-file
              (expand-file-name ".gnus-export-" (file-name-directory file)))))
    (unwind-protect
        (progn
          (with-temp-buffer
            (set-buffer-multibyte nil)
            (let ((nnimap-fetch-partial-articles nil))
              (dolist-with-progress-reporter (id ids) "Exporting messages..."
                (erase-buffer)
                (unless (and (gnus-request-article id group (current-buffer))
                             (> (buffer-size) 0))
                  (error "Cannot fetch message %s from %s" id group))
                (let ((inhibit-message t)
                      (message-log-max nil))
                  (gnus-output-to-mail tmp)))))
          (rename-file tmp file)
          (setq tmp nil))
      (when tmp (delete-file tmp)))))

(defun my/gnus-export-mbox ()
  "Export a Gnus folder or selected messages to a new mbox file.
In Group, take all messages, prompting for how many of the newest
to take if there are more than 50.  In Summary, export the active
region or, without a region, messages marked with #.  Leave marks
and read status alone."
  (interactive)
  (let* ((summary (derived-mode-p 'gnus-summary-mode))
         (group (cond (summary gnus-newsgroup-name)
                      ((derived-mode-p 'gnus-group-mode) (gnus-group-group-name))))
         (ids (cond ((not group) (user-error "Choose a Gnus folder or summary"))
                    (summary (my/gnus-export--selection))
                    (t (my/gnus-export--group-ids group))))
         (name (concat (replace-regexp-in-string
                        "[^[:alnum:]_.-]+" "_" (gnus-group-short-name group))
                       ".mbox")))
    (unless (and ids (seq-every-p (lambda (id) (and (integerp id) (> id 0))) ids))
      (user-error "Select only real messages"))
    (let* ((prompt (format "Export %d messages to new mbox: " (length ids)))
           (file (expand-file-name
                  (read-file-name prompt (expand-file-name "~/") nil nil name))))
      (my/gnus-export--write group ids file)
      (message "Exported %d messages to %s" (length ids) file))))

(provide 'my-gnus-export)
;;; my-gnus-export.el ends here
