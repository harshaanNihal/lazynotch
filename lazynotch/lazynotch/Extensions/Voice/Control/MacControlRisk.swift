import Foundation

/// What must be asked before it happens. The words over-match on purpose: a needless question costs a click,
/// a missed one can send or delete.
nonisolated enum MacControlRisk {
    enum Mode: String, Sendable { case ask, auto }
    enum Verdict: Equatable { case go, ask, countdown }

    /// Whole words or their beginnings.
    private static let english = [
        "send", "delet", "remov", "erase", "trash", "unsend", "resend", "repay", "uninstall", "reinstall", #"bin\b"#, "pay", "buy", "order", "purchas", "install", "submit",
        "post", "publish", "shar", "discard", "don.?t save", "repl", "forward", "sign ?out", "log ?out", "quit",
        "empty", "reset", "overwrit", "archiv", "unsubscri", "subscri", "declin", "accept", "leave", "block", "report",
        "confirm", "transfer", "donat", "check ?out", "wipe", "clear", "move to", "cancel (event|order|subscription|meeting)",
    ]
    private static let englishPattern = try? NSRegularExpression(pattern: #"\b("# + english.joined(separator: "|") + ")")

    /// Japanese, Korean, Vietnamese and both Chinese: found anywhere in the name, since these mostly have no word breaks.
    private static let other = [
        "送信", "送る", "削除", "消去", "破棄", "ゴミ箱", "支払", "購入", "注文", "インストール", "提出", "投稿", "公開", "共有", "返信",
        "転送", "サインアウト", "ログアウト", "保存しない", "取り消", "退出",
        "보내", "전송", "삭제", "지우", "제거", "휴지통", "결제", "지불", "구매", "주문", "설치", "제출", "게시", "공유", "답장", "전달",
        "로그아웃", "저장 안", "폐기", "버리",
        "gửi", "xóa", "xoá", "thùng rác", "thanh toán", "mua", "đặt hàng", "cài đặt", "nộp", "đăng", "chia sẻ", "trả lời",
        "chuyển tiếp", "không lưu", "hủy", "huỷ", "bỏ",
        "发送", "删除", "移除", "抹掉", "废纸篓", "支付", "付款", "购买", "订购", "安装", "提交", "发布", "分享", "共享", "回复", "转发",
        "退出登录", "注销", "不存储", "不保存", "丢弃", "清空", "取消",
        "傳送", "寄出", "刪除", "清除", "垃圾桶", "購買", "訂購", "安裝", "發佈", "發布", "回覆", "轉寄", "登出", "不儲存", "捨棄",
    ]

    private static let sendNames = ["send", "送信", "보내기", "gửi", "发送", "傳送"]
    static let languages = ["en", "ja", "ko", "vi", "zh"]

    static func hasRiskyWord(_ text: String) -> Bool {
        let folded = text.precomposedStringWithCanonicalMapping.lowercased()
        let range = NSRange(folded.startIndex..., in: folded)
        return englishPattern?.firstMatch(in: folded, range: range) != nil || other.contains { folded.contains($0) }
    }

    /// No name, or one in a script or language the word list doesn't cover.
    static func isUnknown(_ name: String, language: String) -> Bool {
        let letters = name.unicodeScalars.filter { $0.properties.isAlphabetic }
        guard !letters.isEmpty, languages.contains(String(language.prefix(2)).lowercased()) else { return true }
        let covered: [ClosedRange<UInt32>] = [
            0x41...0x24F, 0x300...0x36F, 0x1100...0x11FF, 0x1E00...0x1EFF, 0x3005...0x30FF, 0x3130...0x318F,
            0x3400...0x9FFF, 0xAC00...0xD7AF, 0xF900...0xFAFF, 0xFF00...0xFFEF,
        ]
        return letters.contains { letter in !covered.contains { $0.contains(letter.value) } }
    }

    /// Point 7: any one of these asks.
    static func isRisky(_ element: MacControlElement, language: String, modelSays: Bool) -> Bool {
        // An identifier like "moveToTrash" or "Mail.send" is read as words.
        let identifier = element.identifier.replacingOccurrences(
            of: #"([a-z])([A-Z])"#, with: "$1 $2", options: .regularExpression
        ).replacingOccurrences(of: #"[._:\-]"#, with: " ", options: .regularExpression)
        return modelSays || element.inDialog || isUnknown(element.name, language: language)
            || hasRiskyWord(element.name) || hasRiskyWord(identifier)
    }

    /// Mail's own Send button, the one Send that was checked on a real Mac, and nothing else against it.
    static func isSend(_ element: MacControlElement, bundle: String, language: String, modelSays: Bool) -> Bool {
        bundle == MacControlCore.mail && element.identifier == "send" && !element.inDialog && !modelSays
            && !isUnknown(element.name, language: language)
            && sendNames.contains(element.name.precomposedStringWithCanonicalMapping.lowercased())
    }

    /// A press. `recipientIsReadable` keeps a Send with nobody on the card from going by itself.
    static func verdict(
        _ element: MacControlElement, bundle: String, language: String, modelSays: Bool,
        mode: Mode, recipientIsReadable: Bool
    ) -> Verdict {
        guard isRisky(element, language: language, modelSays: modelSays) else { return .go }
        guard mode == .auto, recipientIsReadable,
              isSend(element, bundle: bundle, language: language, modelSays: modelSays)
        else { return .ask }
        return .countdown
    }
}
