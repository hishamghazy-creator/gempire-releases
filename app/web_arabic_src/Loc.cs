using Microsoft.JSInterop;

namespace Gempire.Web.Localization;

public enum AppLanguage { English, Arabic }

/// <summary>
/// UI language + direction. English strings are the keys: <c>L["Save"]</c>
/// returns the Arabic text when Arabic is active and a translation exists,
/// otherwise the original English -- so an untranslated string degrades to
/// English instead of a missing-key placeholder. Persisted per browser (not
/// per user; localStorage) so the login screen already renders in the chosen language.
/// </summary>
public sealed class Loc(IJSRuntime js)
{
    public AppLanguage Language { get; private set; } = AppLanguage.English;
    public bool IsArabic => Language == AppLanguage.Arabic;
    public string Dir => IsArabic ? "rtl" : "ltr";
    public event Action? Changed;

    public string this[string? english] => T(english);

    private static bool TryGet(string key, out string ar) =>
        ArabicStringsFixes.Map.TryGetValue(key, out ar!) ||
        ArabicStringsAudit.Map.TryGetValue(key, out ar!) ||
        ArabicStringsUiOrg.Map.TryGetValue(key, out ar!) ||
        ArabicStrings.Map.TryGetValue(key, out ar!) || ArabicStringsExtra.Map.TryGetValue(key, out ar!)
        || ArabicStringsAccess.Map.TryGetValue(key, out ar!) || ArabicStringsConsolidation.Map.TryGetValue(key, out ar!)
        || ArabicStringsMail.Map.TryGetValue(key, out ar!) || ArabicStringsApproval.Map.TryGetValue(key, out ar!)
        || ArabicStringsLifecycle.Map.TryGetValue(key, out ar!)
        || ArabicStringsLateWork.Map.TryGetValue(key, out ar!)
        || ArabicStringsKpi.Map.TryGetValue(key, out ar!)
        || ArabicStringsHr2.Map.TryGetValue(key, out ar!)
        || ArabicStringsHr3.Map.TryGetValue(key, out ar!) || ArabicStringsBoard.Map.TryGetValue(key, out ar!)
        || ArabicStringsRequests.Map.TryGetValue(key, out ar!);

    public string T(string? english)
    {
        // Hisham 2026-12-01: a post waiting for approval is shown as "Under Review" everywhere (the stored status value is unchanged).
        if (english == "Pending Approval") english = "Under Review";
        if (string.IsNullOrEmpty(english) || !IsArabic) return english ?? "";
        if (TryGet(english, out var ar)) return ar;
        var trimmed = english.Trim();
        if (trimmed.Length != english.Length && TryGet(trimmed, out ar)) return ar;
        return english;
    }

    private static readonly string[] EnMonths = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" };
    private static readonly string[] ArMonths = { "يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر" };
    private static readonly string[] EnDays = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" };
    private static readonly string[] ArDays = { "الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت" };

    /// <summary>Formats a date/time; in Arabic, month/day names and AM/PM are
    /// Arabic (Gregorian, Latin digits like the rest of the UI). Does not
    /// depend on browser ICU data, which Blazor WASM does not ship by default.
    /// English output is unchanged from a plain d.ToString(format).</summary>
    public string Date(DateTime d, string format)
    {
        if (!IsArabic) return d.ToString(format);
        var s = d.ToString(format, System.Globalization.CultureInfo.InvariantCulture);
        for (var i = 0; i < 12; i++)
        {
            s = s.Replace(EnMonths[i], ArMonths[i]);
            s = System.Text.RegularExpressions.Regex.Replace(s, $@"\b{EnMonths[i][..3]}\b", ArMonths[i]);
        }
        for (var i = 0; i < 7; i++)
        {
            s = s.Replace(EnDays[i], ArDays[i]);
            s = System.Text.RegularExpressions.Regex.Replace(s, $@"\b{EnDays[i][..3]}\b", ArDays[i]);
        }
        s = System.Text.RegularExpressions.Regex.Replace(s, @"\bAM\b", "ص");
        return System.Text.RegularExpressions.Regex.Replace(s, @"\bPM\b", "م");
    }

    public string? Date(DateTime? d, string format) => d is { } v ? Date(v, format) : null;
    public string Date(DateTimeOffset d, string format) => Date(d.DateTime, format);
    public string? Date(DateTimeOffset? d, string format) => d is { } v ? Date(v.DateTime, format) : null;
    public string Date(DateOnly d, string format) => Date(d.ToDateTime(TimeOnly.MinValue), format);

    /// <summary>Arabic-safe date + time for chips and cards: Arabic month name,
    /// Latin digits, wrapped in bidi isolates so the Arabic words and the
    /// numbers keep their order inside an RTL line instead of jumping around
    /// (Hisham, 2026-12-07: the notifications date read garbled).</summary>
    public string DateBidi(DateTime d) =>
        IsArabic ? "\u2068" + Date(d, "d MMM yyyy، h:mm tt") + "\u2069" : d.ToString("MMM d, yyyy 'at' h:mm tt");
    public string DateBidi(DateTimeOffset d) => DateBidi(d.DateTime);
    public string DayBidi(DateTime d) =>
        IsArabic ? "\u2068" + Date(d, "d MMM yyyy") + "\u2069" : d.ToString("MMM d, yyyy");
    public string DayBidi(DateOnly d) => DayBidi(d.ToDateTime(TimeOnly.MinValue));
    public string? DateBidi(DateTime? d) => d is { } v ? DateBidi(v) : null;
    public string? DateBidi(DateTimeOffset? d) => d is { } v ? DateBidi(v) : null;
    public string? DayBidi(DateTime? d) => d is { } v ? DayBidi(v) : null;
    public string? DayBidi(DateTimeOffset? d) => d is { } v ? DayBidi(v) : null;
    public string? DayBidi(DateOnly? d) => d is { } v ? DayBidi(v) : null;
    public string DateBidi(DateOnly d) => DayBidi(d);
    public string? DateBidi(DateOnly? d) => DayBidi(d);

    /// <summary>Counted noun in the right form for the language, instead of a
    /// "(s)" placeholder that reads like a code ("3 محادثات").</summary>
    public string Count(int n, string enOne, string enMany, string arOne, string arMany) =>
        IsArabic ? (n == 1 ? arOne : arMany) : (n == 1 ? enOne : enMany);
    public string? Date(DateOnly? d, string format) => d is { } v ? Date(v, format) : null;

    /// <summary>Counted unit after a number: "1 مهمة واحدة", "3 مهام". Arabic
    /// reads "1 مهام" wrong (audit 2026-12-17). A unit with no singular entry
    /// in the maps falls back to its plural.</summary>
    public string Unit(double? value, string unit) =>
        IsArabic && value is { } v && Math.Abs(v - 1) < 0.0001 && TryGet(unit + " · one", out var one) ? one : T(unit);

    /// <summary>Isolates a Latin-only value (a name, a key, a code) inside an
    /// RTL line so its punctuation stays put instead of jumping to the left
    /// end -- the audit's ".MOSTAPHA GHAZY" and ".backup_run_completed".
    /// Arabic text is returned untouched; mixed text is left to the caller.</summary>
    public string Isolate(string? text)
    {
        if (!IsArabic || string.IsNullOrWhiteSpace(text)) return text ?? "";
        foreach (var c in text) if (c >= '\u0600' && c <= '\u06FF') return text;
        return "\u2066" + text + "\u2069";
    }

    /// <summary>Money always carries its currency: /finance/reports printed bare
    /// numbers with no unit (audit 2026-12-17).</summary>
    public string Money(decimal amount, string? currency = null) =>
        amount.ToString("N2") + " " + (string.IsNullOrWhiteSpace(currency) ? (IsArabic ? "ج.م" : "EGP") : currency);

    /// <summary>Translates a displayed value (enum member, backend status string).</summary>
    public string T(object? value) => value switch
    {
        null => "",
        string s => T(s),
        Enum e => TEnum(e.ToString()),
        _ => value.ToString() ?? ""
    };

    private string TEnum(string name)
    {
        if (!IsArabic) return name;
        if (TryGet(name, out var ar)) return ar;
        var spaced = System.Text.RegularExpressions.Regex.Replace(name, "(?<=[a-z])(?=[A-Z])", " ");
        return TryGet(spaced, out ar) ? ar : name;
    }

    /// <summary>Stage names are DATA, not resources: the database stores the
    /// company's own stage names in whichever language they were created in, so
    /// a board set to English still printed تصميم، مراجعة، جاهز للنشر (Hisham,
    /// 2026-12-17). This resolves a stored name to the UI language at the point
    /// of display, without renaming anything in the database. His rule from
    /// 2026-12-04: English names in the English UI, Arabic in Arabic. Anything
    /// the map does not know passes through untouched, so a stage the team adds
    /// later is never blanked out.</summary>
    private static readonly (string Ar, string En)[] StageNames =
    [
        ("الشهور", "Months"),
        ("كونتنت", "Content"),
        ("إنتاج الميديا", "Media Production"),
        ("ميديا برودكشن", "Media Production"),
        ("تصميم", "Design"),
        ("مراجعة", "Review"),
        ("جاهز للنشر", "Ready to Publish"),
        ("محطة النشر", "Publishing Station"),
        ("تم النشر", "Published"),
        ("منشورة", "Published"),
    ];

    public string Stage(string? stored)
    {
        var name = (stored ?? "").Trim();
        if (name.Length == 0) return "";
        foreach (var (ar, en) in StageNames)
        {
            if (IsArabic)
            {
                if (string.Equals(name, en, StringComparison.OrdinalIgnoreCase)) return ar;
            }
            else if (string.Equals(name, ar, StringComparison.Ordinal)) return en;
        }
        return name;
    }

    /// <summary>Translated format string: L.F("{0} pending", n).</summary>
    public string F(string englishFormat, params object?[] args) => string.Format(T(englishFormat), args);

    public async Task LoadAsync()
    {
        try { Language = await js.InvokeAsync<string>("gempireLang.get") == "ar" ? AppLanguage.Arabic : AppLanguage.English; }
        catch (Exception) { Language = AppLanguage.English; }
    }

    public async Task SetAsync(AppLanguage language)
    {
        if (language == Language) return;
        Language = language;
        try { await js.InvokeVoidAsync("gempireLang.apply", IsArabic ? "ar" : "en", true); } catch (Exception) { }
        Changed?.Invoke();
    }
}
