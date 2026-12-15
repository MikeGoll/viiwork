#!/bin/bash

# Configuration
CONFIG_FILE="viiwork.yaml"
BACKUP_FILE="${CONFIG_FILE}.bak"

# Determine sed command based on OS
if [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS requires an empty string argument for -i to work
    SED_INPLACE="sed -i '' -E"
else
    # Linux/Unix
    SED_INPLACE="sed -i -E"
fi

# Function to escape characters for sed replacement string
escape_for_sed() {
    printf '%s' "$1" | sed 's/[\\&]/\\&/g'
}

# Check if model path is provided as argument
if [ $# -gt 0 ]; then
    NEW_PATH="$1"
else
    echo "Enter the full path to the model file:"
    read -r NEW_PATH
fi

# Validate input
if [ -z "$NEW_PATH" ]; then
    echo "Error: Model path cannot be empty."
    exit 1
fi

# Check if config file exists
if [ ! -f "$CONFIG_FILE" ]; then
    echo "Error: Configuration file '$CONFIG_FILE' not found."
    exit 1
fi

# Derive the model name from the path:
# - If the file sits in a subdirectory under models/, use the subdirectory name
#   (ex. models/Qwen4-UD-Q4_K_XL/foo-00001-of-00002.gguf -> Qwen4-UD-Q4_K_XL)
# - Otherwise use the GGUF filename without the .gguf extension
#   (ex. Qwen3.8-27B-UD-Q8_K_XL.gguf -> Qwen3.8-27B-UD-Q8_K_XL)
IFS='/' read -r -a PATH_PARTS <<< "$NEW_PATH"
LAST_INDEX=$(( ${#PATH_PARTS[@]} - 1 ))
MODEL_NAME="${PATH_PARTS[$LAST_INDEX]%.gguf}"
for (( i=0; i<LAST_INDEX; i++ )); do
    if [[ "${PATH_PARTS[$i]}" == "models" ]] && (( i + 1 < LAST_INDEX )); then
        MODEL_NAME="${PATH_PARTS[$(( i + 1 ))]}"
        break
    fi
done

# Create a backup
cp "$CONFIG_FILE" "$BACKUP_FILE"

# Prepare the escaped path and model name for safe sed insertion
SAFE_PATH=$(escape_for_sed "$NEW_PATH")
SAFE_NAME=$(escape_for_sed "$MODEL_NAME")

# Perform the replacements (note the -E flag for backreference support)
echo "Updating model path to: $NEW_PATH"
${SED_INPLACE} "s#^([[:space:]]*path:[[:space:]]*).*#\1${SAFE_PATH}#" "$CONFIG_FILE"

echo "Updating model name to: $MODEL_NAME"
${SED_INPLACE} "s#^([[:space:]]*-[[:space:]]+name:[[:space:]]*).*#\1${SAFE_NAME}#" "$CONFIG_FILE"

# Verify the changes
if grep -q "^ *path:.*${NEW_PATH}" "$CONFIG_FILE" && grep -q "^ *-[[:space:]]*name:.*${MODEL_NAME}" "$CONFIG_FILE"; then
    echo "SUCCESS: Path and name updated in '$CONFIG_FILE'"
    vim $CONFIG_FILE;
    echo "Restarting docker with 'docker compose down && docker compose up -d'"
    sudo docker compose down && sudo docker compose up -d
else
    echo "WARNING: Could not verify the updates. Check if 'path' and 'name' exist in the file."
    cp "$BACKUP_FILE" "$CONFIG_FILE"
    exit 1
fi

echo "Done."
