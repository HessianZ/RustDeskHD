#[cfg(target_os = "android")]
pub fn is_hd() -> bool {
    let dir = hbb_common::config::APP_DIR.read().unwrap();
    std::path::Path::new(dir.as_str())
        .iter()
        .any(|part| part == "io.github.hessianz.rustdeskhd")
}

pub fn target(peer: &str, global: impl FnOnce() -> String, unrestricted: bool) -> i32 {
    let fps = peer
        .parse::<i32>()
        .ok()
        .filter(|v| (5..=120).contains(v))
        .unwrap_or_else(|| global().parse().unwrap_or(60));
    if unrestricted {
        fps
    } else {
        fps.min(30)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn login_and_reconnect_preserve_preferences() {
        for (peer, global, expected) in [
            ("", "60", 60),
            ("", "30", 30),
            ("", "45", 45),
            ("30", "60", 30),
            ("90", "45", 90),
        ] {
            let login = |direct| target(peer, || global.into(), direct);
            assert_eq!(login(true), expected);
            assert_eq!(login(false), expected.min(30));
            assert_eq!(login(true), expected);
        }
    }
}
