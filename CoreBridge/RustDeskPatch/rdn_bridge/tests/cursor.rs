    fn cursor_fixture(width: i32, height: i32, colors: Vec<u8>) -> CursorData {
        CursorData {
            id: 7,
            hotx: 1,
            hoty: 2,
            width,
            height,
            colors: colors.into(),
            ..Default::default()
        }
    }

    #[test]
    fn native_viewer_cursor_decodes_compressed_and_raw_rgba() {
        let rgba: Vec<u8> = (0..2 * 3 * 4).map(|value| value as u8).collect();
        let compressed = cursor_fixture(2, 3, hbb_common::compress::compress(&rgba));
        assert_eq!(native_viewer_cursor_rgba(&compressed, false), Some(rgba.clone()));
        let raw = cursor_fixture(2, 3, rgba.clone());
        assert_eq!(native_viewer_cursor_rgba(&raw, false), Some(rgba));
    }

    #[test]
    fn native_viewer_cursor_keeps_the_hidden_sentinel() {
        let hidden = cursor_fixture(1, 1, hbb_common::compress::compress(&[0, 0, 0, 0]));
        assert_eq!(native_viewer_cursor_rgba(&hidden, true), Some(vec![0, 0, 0, 0]));
    }

    #[test]
    fn native_viewer_cursor_rejects_malformed_shapes() {
        assert!(native_viewer_cursor_rgba(&cursor_fixture(0, 1, vec![0; 4]), false).is_none());
        assert!(native_viewer_cursor_rgba(&cursor_fixture(1, -1, vec![0; 4]), false).is_none());
        let oversized = MAX_CURSOR_DIMENSION + 1;
        assert!(native_viewer_cursor_rgba(&cursor_fixture(oversized, 1, vec![]), false).is_none());
        let short = cursor_fixture(8, 8, hbb_common::compress::compress(&[0; 12]));
        assert!(native_viewer_cursor_rgba(&short, false).is_none());
        let long = cursor_fixture(1, 1, hbb_common::compress::compress(&[0; 64]));
        assert!(native_viewer_cursor_rgba(&long, false).is_none());
    }

    #[test]
    fn native_viewer_cursor_converts_premultiplied_linux_pixels() {
        let premultiplied = vec![64, 32, 0, 128, 255, 255, 255, 255, 0, 0, 0, 0];
        let cursor = cursor_fixture(3, 1, premultiplied.clone());
        assert_eq!(
            native_viewer_cursor_rgba(&cursor, true),
            Some(vec![128, 64, 0, 128, 255, 255, 255, 255, 0, 0, 0, 0])
        );
        assert_eq!(native_viewer_cursor_rgba(&cursor, false), Some(premultiplied));
    }
