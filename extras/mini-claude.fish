# mini Claude reagisce ai comandi del terminale: un comando fallito lo rattrista,
# un comando lungo (15 s o più) finito bene lo fa festeggiare.
# Installazione: copia questo file in ~/.config/fish/conf.d/ (vale per le nuove shell).
# Se il mini Claude non gira non fa niente; la chiamata parte in background, senza ritardi.
status is-interactive; or return

function __mini_claude_postexec --on-event fish_postexec
    set -l st $status
    set -l dur $CMD_DURATION
    set -l cmd (string trim -- $argv[1])
    test -n "$cmd"; or return
    set -l name (string split -f1 ' ' -- $cmd)
    if test $st -ne 0
        # Ctrl+C, pipe chiusa, kill; ricerche e confronti che "falliscono" quando non trovano niente
        contains -- $st 130 141 143; and return
        contains -- $name grep rg ag ack diff cmp test '[' pgrep pidof which type command false man; and return
    else
        test $dur -ge 15000; or return
        # programmi interattivi: restano aperti a lungo ma non sono "lavoro finito"
        contains -- $name nvim vim vi nano micro hx helix emacs less more man ssh mosh tmux zellij screen \
            top htop btop claude yazi ranger lf fish bash zsh python python3 node ipython watch mpv vlc \
            journalctl tail sudoedit; and return
    end
    set -l pid (pgrep -f '^qs -p .*mini-claude/shell.qml' | head -n 1)
    test -n "$pid"; or return
    command qs ipc --pid $pid call miniclaude term $st $dur (string sub -l 80 -- $cmd) >/dev/null 2>&1 &
    disown $last_pid 2>/dev/null
end
