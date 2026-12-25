;;; dired-compiler.el --- Compile/run the current file based on its language  -*- lexical-binding: t -*-

;; Author: girlsandgpu and Claude!!!
;; Version: 0.1.0
;; Package-Requires: ((emacs "29.1"))

;; Usage:
;;   (require 'dired-compiler)
;;   (keymap-global-set "C-c c" #'dired-compiler)
;;
;; With a prefix argument (C-u C-c c) the command runs immediately without
;; asking for confirmation.

;;; Code:

(require 'compile)
(require 'dired)
(require 'format-spec)

(setq-default compile-command "")

(defgroup dired-compiler nil
  "Compile or run the current file based on its language."
  :group 'tools
  :prefix "dired-compiler-")

(defun dired-compiler--python-command ()
  "Return the template used to run Python files."
  (concat (if (and (boundp 'python-shell-interpreter)
                   (stringp python-shell-interpreter))
              python-shell-interpreter
            "python3")
          " -u %f"))

(defcustom dired-compiler-commands
  '(("cu"   . "nvcc -o %s %f && ./%s")
    ("c"    . "gcc -Wall -O2 -o %s %f && ./%s")
    ("cpp"  . "g++ -Wall -O2 -std=c++20 -o %s %f && ./%s")
    ("cc"   . "g++ -Wall -O2 -std=c++20 -o %s %f && ./%s")
    ("cxx"  . "g++ -Wall -O2 -std=c++20 -o %s %f && ./%s")
    ("py"   . dired-compiler--python-command)
    ("rs"   . "rustc -O %f && ./%s")
    ("go"   . "go run %f")
    ("zig"  . "zig run %f")
    ("lean" . "lean %f")
    ("hs"   . "runghc %f")
    ("java" . "java %f")
    ("js"   . "node %f")
    ("lua"  . "lua %f")
    ("rb"   . "ruby %f")
    ("pl"   . "perl %f")
    ("sh"   . "bash %f"))
  "Alist mapping file extensions to command templates.
Each value is either a template string or a function of no arguments
returning one.  See the package commentary for the available %-escapes."
  :type '(alist :key-type (string :tag "Extension")
                :value-type (choice (string :tag "Template")
                                    (function :tag "Function returning a template"))))

(defcustom dired-compiler-confirm t
  "When non-nil, let the user edit the guessed command before running it."
  :type 'boolean)

(defcustom dired-compiler-prefer-makefile nil
  "When non-nil, run `make' if the file's directory has a Makefile."
  :type 'boolean)

(defun dired-compiler--current-file ()
  "Return the absolute name of the file the user is on."
  (let ((file (if (derived-mode-p 'dired-mode)
                  (dired-get-filename nil t)
                buffer-file-name)))
    (cond
     ((null file) (user-error "No file here to compile"))
     ((file-directory-p file) (user-error "%s is a directory"
                                          (file-name-nondirectory file)))
     (t file))))

(defun dired-compiler--template (file)
  "Return the command template for FILE, or nil if its language is unknown."
  (let* ((dir (file-name-directory file))
         (ext (downcase (or (file-name-extension file) "")))
         (entry (cdr (assoc ext dired-compiler-commands))))
    (cond
     ((and dired-compiler-prefer-makefile
           (seq-some (lambda (name) (file-exists-p (expand-file-name name dir)))
                     '("Makefile" "makefile" "GNUmakefile")))
      "make")
     ((functionp entry) (funcall entry))
     (t entry))))

(defun dired-compiler-command-for (file)
  "Return the shell command that compiles or runs FILE, or nil."
  (when-let* ((template (dired-compiler--template file)))
    (let ((name (file-name-nondirectory file)))
      (format-spec template
                   `((?f . ,(shell-quote-argument name))
                     (?s . ,(shell-quote-argument (file-name-sans-extension name)))
                     (?d . ,(shell-quote-argument (file-name-directory file)))
                     (?F . ,(shell-quote-argument file)))))))

;;;###autoload
(defun dired-compiler (&optional no-confirm)
  "Compile or run the file at point (Dired) or the current buffer's file.
The command is chosen from `dired-compiler-commands' by file extension.
With prefix argument NO-CONFIRM, run it without asking."
  (interactive "P")
  (let* ((file (dired-compiler--current-file))
         (default-directory (file-name-directory file))
         (guess (dired-compiler-command-for file))
         (command (if (and guess (or no-confirm (not dired-compiler-confirm)))
                      guess
                    (read-shell-command
                     (if guess
                         "Compile: "
                       (format "Compile (no rule for .%s): "
                               (or (file-name-extension file) "")))
                     (or guess compile-command)
                     'compile-history))))
    (setq compile-command command)
    (compile command)))

(provide 'dired-compiler)
;;; dired-compiler.el ends here
