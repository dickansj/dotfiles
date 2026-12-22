# Translate a PDF with DeepL, using a private Python venv it sets up itself

function run-translate
    if test (count $argv) -lt 2
        echo "Usage: run-translate input.pdf output.pdf [--lang EN] [--txt]"
        return 1
    end

    set --local utility_dir ~/.dotfiles/utility
    set --local venv_dir $utility_dir/deepl-env
    set --local script_path $utility_dir/translate_pdf.py
    # calling the venv's python directly is enough to use its packages; never
    #   activating it means there's nothing to undo in your shell afterward
    set --local python $venv_dir/bin/python
    set --local key_file $venv_dir/deepl-api-key

    if not test -f $script_path
        echo "❌ translate_pdf.py not found at $script_path"
        return 1
    end

    if not test -x $python
        echo "Creating virtual environment at $venv_dir..."
        python3 -m venv $venv_dir; or return 1
    end
    if not $python -c "import PyPDF2, requests, reportlab, tqdm" 2>/dev/null
        $python -m pip install PyPDF2 requests reportlab tqdm; or return 1
    end

    # an already-set DEEPL_API_KEY wins; then the saved key; then ask once
    set --local key $DEEPL_API_KEY
    if test -z "$key"; and test -f $key_file
        read key <$key_file
    end
    if test -z "$key"
        read -s -P "Enter your DeepL API Key: " key
        echo "" # newline after silent input
        if test -z "$key"
            echo "❌ No key entered."
            return 1
        end
        touch $key_file; and chmod 600 $key_file; and echo $key >$key_file
        or return 1
        echo "✅ Key saved. To change it, delete $key_file"
    end

    # set for this one command only, so the key never lingers in the shell
    DEEPL_API_KEY=$key $python $script_path $argv
end
