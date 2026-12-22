#!/usr/bin/sh

usage() {
    cat <<EOF
$0 - Oft-used video conversions.
Usage: $0 FILE [--audio] [--start TIME] [--length TIME | --stop TIME] [--scale FACTOR] [--crf N]
EOF
}

exit_with_error() {
    [ "$*" ] && printf '%s\n' "$*" >&2
    exit 1
}

usage_error() {
    exit_with_error "$*
$(usage)"
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --help) usage; exit 0;;
        --audio) audio=1;;
        --start|--length|--stop|--scale|--crf)
            [ "$#" -ge 2 ] || usage_error "$1 requires a value"
            case "$1" in
                --start) start="$2";;
                --length) length="$2";;
                --stop) stop="$2";;
                --scale) scale="$2";;
                --crf) crf="$2";;
            esac
            edit_flags=1
            shift;;
        -*) usage_error "unknown option: $1";;
        *) [ -z "$file" ] || usage_error "unexpected argument: $1"; file="$1";;
    esac
    shift
done
[ "$length" ] && [ "$stop" ] && usage_error '--length and --stop are mutually exclusive'
[ -z "$file" ] && file="capture-$(date +%Y%m%d-%H%M%S).mkv"

get_video_codec() {
    ffprobe -v error -select_streams v:0 -show_entries stream=codec_name -of csv=p=0 "$1"
}

exit_with_error_if_not_video() {
    video_to_check="$1"
    error_message="'$1' is not a recognized video file"
    shift
    [ -n "$1" ] && error_message="$* - $error_message"
    [ -n "$(get_video_codec "$video_to_check")" ] || exit_with_error "$error_message"
}

# ProRes format gives us full timing control.

is_prores() {
    [ "$(get_video_codec "$1" 2>/dev/null)" = prores ]
}

encode_prores() {
    ffmpeg -n -i "$1" \
        -codec:v prores_ks -profile:v 3 -vendor ap10 \
        -pix_fmt yuv422p10le -r 60 -codec:a pcm_s16le \
        "$2"
}

if [ -e "$file" ]; then
    [ "$audio" ] && usage_error "'$file' exists and '--audio' only applies when capturing a new file"
    exit_with_error_if_not_video "$file"
else
    case "${file##*/}" in
        *.*) ;;
        *) file="$file.mkv" ;;
    esac
    [ -e "$file" ] && exit_with_error "file '$file' already exists"
    set -- --file "$file"
    [ "$audio" ] && set -- --audio "$@"
    trap : INT
    wf-recorder "$@"
    trap - INT
    exit_with_error_if_not_video "$file" "recording failed"
fi

if ! is_prores "$file"; then
    prores_file="$file.mov"
    [ -e "$prores_file" ] && exit_with_error "file '$prores_file' already exists"
    encode_prores "$file" "$prores_file" || exit_with_error "failed to encode '$file' to ProRes"
    file="$prores_file"
fi

if [ "$edit_flags" ]; then
    [ -e "$file.mp4" ] && exit_with_error "file '$file.mp4' already exists"
    set -- -n
    [ "$start" ] && set -- "$@" -ss "$start"
    [ "$length" ] && set -- "$@" -t "$length"
    [ "$stop" ] && set -- "$@" -to "$stop"
    set -- "$@" -i "$file" -codec:v libx264 -preset medium
    [ "$crf" ] && set -- "$@" -crf "$crf"
    set -- "$@" -profile:v main -pix_fmt yuv420p
    if [ "$scale" ]; then
        scale_filter="scale=w='trunc(min(iw*$scale,1280)/2)*2'"
        scale_filter="$scale_filter:h='trunc(min(ih*$scale,720)/2)*2'"
        scale_filter="$scale_filter:force_original_aspect_ratio=decrease"
        set -- "$@" -level:v 3.1 -filter:v "$scale_filter"
    fi
    set -- "$@" -codec:a aac -b:a 128k -ar 48000 -ac 2 -movflags +faststart "$file.mp4"
    ffmpeg "$@"
fi
