use crate::theme::Theme;
use ratatui::{
    style::Style,
    text::{Line, Span},
};
use std::process::Command;
use unicode_width::{UnicodeWidthChar, UnicodeWidthStr};

const FASTFETCH_ARGS: [&str; 8] = [
    "--config",
    "none",
    "--logo",
    "none",
    "--separator",
    " : ",
    "--structure",
    "cpu:gpu:memory:disk",
];

pub struct SystemInfo {
    entries: Vec<InfoEntry>,
}

struct InfoEntry {
    label: &'static str,
    value: String,
}

impl SystemInfo {
    pub fn gather() -> Option<Self> {
        fastfetch_entries()
            .or_else(linux_fallback_entries)
            .map(|entries| Self { entries })
    }

    pub fn entries_len(&self) -> usize {
        self.entries.len()
    }

    pub fn render_lines(&self, theme: &Theme, max_width: usize) -> Vec<Line<'static>> {
        self.entries
            .iter()
            .map(|entry| {
                let label = truncate_value(entry.label, max_width);
                let label_width = label.width();
                let value_width = max_width.saturating_sub(label_width + 1);
                let value = truncate_value(&entry.value, value_width);
                let gap = max_width.saturating_sub(label_width + value.width());
                Line::from(vec![
                    Span::styled(label, Style::default().fg(theme.muted())),
                    Span::raw(" ".repeat(gap)),
                    Span::styled(value, Style::default().fg(theme.cmd_color())),
                ])
            })
            .collect()
    }
}

fn fastfetch_entries() -> Option<Vec<InfoEntry>> {
    let output = Command::new("fastfetch")
        .args(FASTFETCH_ARGS)
        .env("NO_COLOR", "1")
        .output()
        .ok()?;

    output
        .status
        .success()
        .then(|| parse_entries(&String::from_utf8_lossy(&output.stdout)))
}

/// Lightweight fallback for stock SteamOS systems where `fastfetch` is not installed.
fn linux_fallback_entries() -> Option<Vec<InfoEntry>> {
    let os = parse_os_release(&std::fs::read_to_string("/etc/os-release").unwrap_or_default());
    let cpu = parse_cpu_model(&std::fs::read_to_string("/proc/cpuinfo").unwrap_or_default());
    let memory = parse_meminfo(&std::fs::read_to_string("/proc/meminfo").unwrap_or_default());
    let disk = df_disk_usage("/home").or_else(|| df_disk_usage("/"));

    if os.is_none() && cpu.is_none() && memory.is_none() && disk.is_none() {
        return None;
    }

    Some(vec![
        InfoEntry {
            label: "OS",
            value: os.unwrap_or_else(|| "n/a".to_owned()),
        },
        InfoEntry {
            label: "CPU",
            value: cpu.unwrap_or_else(|| "n/a".to_owned()),
        },
        InfoEntry {
            label: "Memory",
            value: memory.unwrap_or_else(|| "n/a".to_owned()),
        },
        InfoEntry {
            label: "Disk",
            value: disk.unwrap_or_else(|| "n/a".to_owned()),
        },
    ])
}

fn parse_os_release(contents: &str) -> Option<String> {
    let mut pretty = None;
    let mut version = None;
    for line in contents.lines() {
        if let Some(value) = line.strip_prefix("PRETTY_NAME=") {
            pretty = Some(value.trim_matches('"').to_owned());
        } else if let Some(value) = line.strip_prefix("VERSION_ID=") {
            version = Some(value.trim_matches('"').to_owned());
        }
    }
    match (pretty, version) {
        (Some(p), Some(v)) if !p.contains(&v) => Some(format!("{p} {v}")),
        (Some(p), _) => Some(p),
        _ => None,
    }
}

fn parse_cpu_model(contents: &str) -> Option<String> {
    contents.lines().find_map(|line| {
        let (key, value) = line.split_once(':')?;
        (key.trim() == "model name").then(|| value.trim().to_owned())
    })
}

fn parse_meminfo(contents: &str) -> Option<String> {
    let mut total_kb = None;
    let mut available_kb = None;
    for line in contents.lines() {
        if let Some(rest) = line.strip_prefix("MemTotal:") {
            total_kb = rest.split_whitespace().next()?.parse::<u64>().ok();
        } else if let Some(rest) = line.strip_prefix("MemAvailable:") {
            available_kb = rest.split_whitespace().next()?.parse::<u64>().ok();
        }
    }
    let total = total_kb?;
    let available = available_kb?;
    let used = total.saturating_sub(available);
    let to_gib = |kb: u64| kb as f64 / (1024.0 * 1024.0);
    Some(format!(
        "{:.2} GiB / {:.2} GiB",
        to_gib(used),
        to_gib(total)
    ))
}

fn df_disk_usage(mount: &str) -> Option<String> {
    let output = Command::new("df")
        .args(["-B1", "--output=used,size", mount])
        .output()
        .ok()?;
    if !output.status.success() {
        return None;
    }
    let stdout = String::from_utf8_lossy(&output.stdout);
    let line = stdout.lines().nth(1)?;
    let mut cols = line.split_whitespace();
    let used = cols.next()?.parse::<u64>().ok()?;
    let size = cols.next()?.parse::<u64>().ok()?;
    let to_gib = |bytes: u64| bytes as f64 / (1024.0 * 1024.0 * 1024.0);
    Some(format!("{:.2} GiB / {:.2} GiB", to_gib(used), to_gib(size)))
}

fn parse_entries(stdout: &str) -> Vec<InfoEntry> {
    let cleaned = strip_ansi_codes(stdout);
    let mut values: [Option<String>; 4] = [None, None, None, None];

    for line in cleaned.lines() {
        let Some((label, value)) = line.trim().split_once(':') else {
            continue;
        };
        let label = label.trim().to_ascii_lowercase();
        let value = value.trim();
        if value.is_empty() {
            continue;
        }
        let index = if label.starts_with("cpu") {
            0
        } else if label.starts_with("gpu") {
            1
        } else if label.starts_with("memory") || label.starts_with("ram") {
            2
        } else if label.starts_with("disk") {
            3
        } else {
            continue;
        };
        if values[index].is_none() {
            values[index] = Some(if index >= 2 {
                // Fastfetch appends utilization and filesystem details after capacity.
                value.split(" (").next().unwrap_or(value).trim().to_owned()
            } else {
                value.to_owned()
            });
        }
    }

    ["CPU", "GPU", "Memory", "Disk"]
        .into_iter()
        .zip(values)
        .map(|(label, value)| InfoEntry {
            label,
            value: value.unwrap_or_else(|| "n/a".to_owned()),
        })
        .collect()
}

fn strip_ansi_codes(input: &str) -> String {
    let mut output = String::with_capacity(input.len());
    let mut chars = input.chars().peekable();
    while let Some(c) = chars.next() {
        if c == '\x1b' && matches!(chars.peek(), Some('[')) {
            chars.next();
            for next in chars.by_ref() {
                if ('@'..='~').contains(&next) {
                    break;
                }
            }
        } else {
            output.push(c);
        }
    }
    output
}

fn truncate_value(value: &str, max_width: usize) -> String {
    if value.width() <= max_width {
        return value.to_owned();
    }
    if max_width == 0 {
        return String::new();
    }
    let mut truncated = String::new();
    let mut width = 0;
    for c in value.chars() {
        let char_width = c.width().unwrap_or(0);
        if width + char_width > max_width - 1 {
            break;
        }
        truncated.push(c);
        width += char_width;
    }
    truncated.push('…');
    truncated
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_full_devices_and_used_total_capacity_in_dashboard_order() {
        let entries = parse_entries(
            "\x1b[34mCPU\x1b[0m : AMD Custom APU 0932 (8) @ 3.50 GHz\n\
             Disk (/) : 100.00 GiB / 500.00 GiB (20%) - ext4\n\
             Memory : 4.00 GiB / 16.00 GiB (25%)\n\
             GPU : AMD Custom GPU 0932 [Integrated]\n",
        );
        assert_eq!(
            entries.iter().map(|e| e.label).collect::<Vec<_>>(),
            ["CPU", "GPU", "Memory", "Disk"]
        );
        assert_eq!(entries[0].value, "AMD Custom APU 0932 (8) @ 3.50 GHz");
        assert_eq!(entries[1].value, "AMD Custom GPU 0932 [Integrated]");
        assert_eq!(entries[2].value, "4.00 GiB / 16.00 GiB");
        assert_eq!(entries[3].value, "100.00 GiB / 500.00 GiB");
    }

    #[test]
    fn missing_devices_are_explicitly_unavailable() {
        let entries = parse_entries("CPU : Test CPU\nGPU : \nUnknown : ignored\n");
        assert_eq!(entries[0].value, "Test CPU");
        assert!(entries[1..].iter().all(|entry| entry.value == "n/a"));
        assert!(parse_entries("").iter().all(|entry| entry.value == "n/a"));
    }

    #[test]
    fn fallback_parsers_handle_steamos_proc_and_os_release() {
        assert_eq!(
            parse_os_release("PRETTY_NAME=\"SteamOS\"\nVERSION_ID=3.9.10\n").as_deref(),
            Some("SteamOS 3.9.10")
        );
        assert_eq!(
            parse_cpu_model("processor\t: 0\nmodel name\t: AMD Custom APU 0932\n").as_deref(),
            Some("AMD Custom APU 0932")
        );
        assert_eq!(
            parse_meminfo("MemTotal:       16777216 kB\nMemAvailable:   12582912 kB\n").as_deref(),
            Some("4.00 GiB / 16.00 GiB")
        );
    }

    #[test]
    fn lines_fit_the_terminal_cell_width_even_with_wide_characters() {
        let info = SystemInfo {
            entries: parse_entries("CPU : 处理器 AMD\nGPU : Graphics\n"),
        };
        for width in 0..40 {
            for line in info.render_lines(&Theme::Compatible, width) {
                assert_eq!(line.width(), width);
            }
        }
        assert_eq!(truncate_value("处理器 AMD", 5), "处理…");
    }
}
