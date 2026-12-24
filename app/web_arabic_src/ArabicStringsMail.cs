namespace Gempire.Web.Localization;

// Internal Mail (Features/CommunicationCenter/Pages/InternalMail.razor).
// Loc.T looks here after the other ArabicStrings* maps.
public static class ArabicStringsMail
{
    public static readonly Dictionary<string, string> Map = new(StringComparer.Ordinal)
    {
        // Folders
        ["Inbox"] = "البريد الوارد",
        ["Starred"] = "المميّزة بنجمة",
        ["Sent"] = "البريد الصادر",
        ["Drafts"] = "المسودات",
        ["Trash"] = "سلة المحذوفات",
        ["Mail folders"] = "مجلدات البريد",
        ["Your address:"] = "عنوانك:",

        // List
        ["Select"] = "تحديد",
        ["Select all"] = "تحديد الكل",
        ["{0} selected"] = "تم تحديد {0}",
        ["Search mail"] = "البحث في البريد",
        ["Results for \"{0}\""] = "نتائج البحث عن \"{0}\"",
        ["Clear search"] = "مسح البحث",
        ["Move to Trash"] = "نقل إلى سلة المحذوفات",
        ["Mark as unread"] = "تمييز كغير مقروءة",
        ["Star"] = "تمييز بنجمة",
        ["Not starred"] = "غير مميّزة بنجمة",
        ["Discard drafts"] = "تجاهل المسودات",
        ["Empty Trash now"] = "إفراغ سلة المحذوفات الآن",
        ["Messages in Trash are deleted forever after {0} days. Deleting only removes your own copy -- other people keep theirs."] = "تُحذف الرسائل الموجودة في سلة المحذوفات نهائيًا بعد {0} يومًا. الحذف يزيل نسختك أنت فقط -- ويحتفظ الآخرون بنسخهم.",
        ["(no subject)"] = "(بدون موضوع)",
        ["(no recipients)"] = "(بدون مستلمين)",
        ["{0} attachment(s)"] = "{0} مرفق",
        ["{0}–{1} of {2}"] = "{0}–{1} من {2}",
        ["Newer"] = "الأحدث",
        ["Older"] = "الأقدم",
        ["Your inbox is empty."] = "صندوق الوارد فارغ.",
        ["No unread mail."] = "لا توجد رسائل غير مقروءة.",
        ["No starred mail. Star messages to find them here quickly."] = "لا توجد رسائل مميّزة بنجمة. ميّز الرسائل بنجمة لتجدها هنا بسرعة.",
        ["You haven't sent any mail yet."] = "لم ترسل أي رسائل بعد.",
        ["No drafts."] = "لا توجد مسودات.",
        ["No mail matches your search."] = "لا توجد رسائل تطابق بحثك.",

        // Reader
        ["Select a message to read it."] = "اختر رسالة لقراءتها.",
        ["Back"] = "رجوع",
        ["to"] = "إلى",
        ["cc"] = "نسخة",
        ["bcc"] = "نسخة مخفية",
        ["me"] = "أنا",
        ["Reply"] = "رد",
        ["Reply all"] = "رد على الكل",
        ["Forward"] = "إعادة توجيه",
        ["Download"] = "تنزيل",
        ["Downloading..."] = "جارٍ التنزيل...",
        ["Continue editing"] = "متابعة التحرير",

        // Compose
        ["New message"] = "رسالة جديدة",
        ["Cc"] = "نسخة",
        ["Bcc"] = "نسخة مخفية",
        ["Name or email address"] = "الاسم أو عنوان البريد الإلكتروني",
        ["Attach files"] = "إرفاق ملفات",
        ["Send (Ctrl+Enter)"] = "إرسال (Ctrl+Enter)",
        ["Discard draft"] = "تجاهل المسودة",
        ["Save & close"] = "حفظ وإغلاق",
        ["Minimize"] = "تصغير",
        ["Expand"] = "توسيع",
        ["Full screen"] = "ملء الشاشة",
        ["Exit full screen"] = "الخروج من ملء الشاشة",
        ["Draft saved"] = "تم حفظ المسودة",
        ["Save draft"] = "حفظ كمسودة",
        ["Draft discarded."] = "تم تجاهل المسودة.",
        ["Message sent."] = "تم إرسال الرسالة.",
        ["Add at least one recipient."] = "أضف مستلمًا واحدًا على الأقل.",
        ["Send this message without a subject?"] = "هل تريد إرسال هذه الرسالة بدون موضوع؟",
        ["Attach at most 20 files at a time."] = "يمكنك إرفاق 20 ملفًا كحد أقصى في المرة الواحدة.",
        ["\"{0}\" is larger than 10 MB."] = "حجم \"{0}\" أكبر من 10 ميجابايت.",
        ["No employee has the address \"{0}\"."] = "لا يوجد موظف بالعنوان \"{0}\".",
        ["Forwarded message"] = "رسالة مُعاد توجيهها",
        ["From:"] = "من:",
        ["Date:"] = "التاريخ:",
        ["Subject:"] = "الموضوع:",
        ["To:"] = "إلى:",
        ["On {0}, {1} wrote:"] = "في {0}، كتب {1}:",

        // Toasts / confirmations
        ["Undo"] = "تراجع",
        ["{0} conversation(s) moved to Trash."] = "تم نقل {0} رسالة إلى سلة المحذوفات.",
        ["{0} draft(s) discarded."] = "تم تجاهل {0} مسودة.",
        ["{0} message(s) restored."] = "تمت استعادة {0} رسالة.",
        ["{0} message(s) deleted forever."] = "تم حذف {0} رسالة نهائيًا.",
        ["Delete {0} message(s) forever? This cannot be undone. Other people keep their own copies."] = "حذف {0} رسالة نهائيًا؟ لا يمكن التراجع عن ذلك. يحتفظ الآخرون بنسخهم.",
        ["Delete every message in Trash forever? This cannot be undone."] = "حذف كل الرسائل الموجودة في سلة المحذوفات نهائيًا؟ لا يمكن التراجع عن ذلك.",
    };
}
