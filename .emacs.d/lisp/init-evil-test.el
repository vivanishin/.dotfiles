;;; init-evil-test.el --- Checks for gf -*- lexical-binding: t; -*-

(require 'ert-x)
(require 'evil)
(require 'init-evil)

(defun vi-test--gf-prompt ()
  "Return the default offered for confirmation by gf."
  (let ((ffap-file-name-with-spaces t))
    (cl-letf (((symbol-function 'ffap-read-file-or-url)
               (lambda (_prompt guess &rest _) (throw 'prompt guess))))
      (catch 'prompt
        (vi--find-file-at-point)
        (ert-fail "Expected a file prompt")))))

(ert-deftest vi-gf-separates-install-arguments ()
  (ert-with-temp-file source :suffix ".conf"
    (ert-with-temp-file target :suffix ".conf"
      (dolist (dest (list target (concat target ".missing")))
        (with-temp-buffer
          (insert "`sudo install -m 0644 " source " " dest "`")
          (goto-char (point-min))
          (dolist (file (list source dest))
            (search-forward file)
            (save-excursion
              (backward-char 3)
              (should (equal file (vi-test--gf-prompt))))))))))

(ert-deftest vi-gf-keeps-spaces-inside-absolute-paths ()
  (ert-with-temp-file file :suffix " Отчёт о распознавании.txt"
    (with-temp-buffer
      (insert "`" file "`")
      (goto-char (point-min))
      (search-forward "распоз")
      (should (equal file (vi-test--gf-prompt))))))

(ert-deftest vi-gf-follows-relative-location-with-spaces ()
  (ert-with-temp-directory dir
    (ert-with-temp-file file :suffix " Отчёт о распознавании.txt"
      :text "one\ntwo\nthree\n" :buffer target
      (save-window-excursion
        (with-temp-buffer
          (let ((default-directory dir)
                (ffap-file-name-with-spaces t)
                (ffap-file-finder #'find-file-literally))
            (insert "`" (file-relative-name file) ":3:5`")
            (goto-char (point-min))
            (search-forward "распоз")
            (vi--find-file-at-point)
            (should (eq (current-buffer) target))
            (should (= (line-number-at-pos) 3))
            (should (= (current-column) 4))))))))
