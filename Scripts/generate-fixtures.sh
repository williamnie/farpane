#!/bin/zsh
set -euo pipefail

repo_dir=${0:A:h:h}
fixture_dir=${FARPANE_FIXTURE_DIR:-"$repo_dir/Fixtures"}
mkdir -p "$fixture_dir"

if ! command -v ffmpeg >/dev/null || ! command -v ffprobe >/dev/null; then
  print -u2 "ffmpeg and ffprobe are required"
  exit 1
fi

generate_fixture() {
  local width=$1
  local height=$2
  local bitrate=$3
  local fps=${4:-30}
  local output="$fixture_dir/hevc-${width}x${height}-$fps.hevc"
  local temporary
  temporary=$(mktemp "$fixture_dir/.fixture.XXXXXX")

  local -a encoder_args
  case "${FARPANE_FIXTURE_ENCODER:-hevc_videotoolbox}" in
    hevc_videotoolbox) encoder_args=(-c:v hevc_videotoolbox -realtime 1 -prio_speed 1) ;;
    libx265) encoder_args=(-c:v libx265 -preset ultrafast) ;;
    *) print -u2 "unsupported fixture encoder"; return 2 ;;
  esac

  ffmpeg -y -hide_banner -loglevel warning \
    -f lavfi -i "testsrc2=size=${width}x${height}:rate=$fps" \
    -t 2 -pix_fmt yuv420p \
    "${encoder_args[@]}" -profile:v main \
    -g "$fps" -bf 0 -b:v "$bitrate" \
    -bsf:v "hevc_metadata=aud=insert:tick_rate=$fps/1:num_ticks_poc_diff_one=1:colour_primaries=1:transfer_characteristics=1:matrix_coefficients=1" \
    -f hevc "$temporary"
  mv "$temporary" "$output"

  ffprobe -v error -f hevc -select_streams v:0 -count_frames \
    -show_entries stream=codec_name,profile,width,height,pix_fmt,color_range,color_space,r_frame_rate,nb_read_frames \
    -of json "$output" > "$output.metadata.json"
  (cd "$fixture_dir" && shasum -a 256 "${output:t}" > "${output:t}.sha256")
}

case "${1:-legacy}" in
  legacy)
    generate_fixture 2048 1152 12M
    generate_fixture 4096 2304 40M ;;
  fps-matrix)
    generate_fixture 1920 1080 12M 60
    generate_fixture 2560 1440 24M 60
    generate_fixture 3840 2160 40M 30
    generate_fixture 3840 2160 40M 60 ;;
  *) print -u2 "expected legacy or fps-matrix"; exit 2 ;;
esac

print "Generated and verified fixtures:"
for metadata in "$fixture_dir"/*.metadata.json; do
  print "  $metadata"
  cat "$metadata"
done
