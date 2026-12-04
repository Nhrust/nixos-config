if [[ $- == *i* && ! -v BASH_EXECUTION_STRING ]] && shopt -q login_shell; then
    exec @fish@ --login
fi
