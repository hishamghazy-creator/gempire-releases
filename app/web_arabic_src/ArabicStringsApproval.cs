namespace Gempire.Web.Localization;

// Stage Approval (Features/Tasks/Components/StageApprovalAction.razor,
// Work Station's "Awaiting your approval", Task Details).
// Loc.T looks here after the other ArabicStrings* maps.
public static class ArabicStringsApproval
{
    public static readonly Dictionary<string, string> Map = new(StringComparer.Ordinal)
    {
        ["Approve & Move to Next Stage"] = "اعتماد ونقل للمرحلة التالية",
        ["Approving..."] = "جارٍ الاعتماد...",
        ["{0} → next: {1}"] = "{0} ← التالي: {1}",
        ["Approved. {0} is done; the work moves to {1}."] = "تم الاعتماد. اكتملت {0}، والعمل ينتقل إلى {1}.",
        ["Request modification"] = "طلب تعديل",
        ["Approval comments (optional)"] = "ملاحظات الاعتماد (اختياري)",
        ["Modification requested. The stage went back to its performer."] = "تم طلب التعديل. رجعت المرحلة لمنفّذها.",
        ["Rejected. The stage returns to its performer."] = "تم الرفض. ترجع المرحلة لمنفّذها.",
        ["Awaiting your approval"] = "في انتظار اعتمادك",
        ["Stages you are assigned to approve"] = "المراحل المسندة إليك لاعتمادها",
        ["Nothing is waiting for your approval."] = "لا يوجد شيء في انتظار اعتمادك.",
        ["Stage:"] = "المرحلة:",
        ["Submitted"] = "تم الإرسال",
        ["Open"] = "فتح",
        ["Under review -- awaiting the assigned approver"] = "قيد المراجعة -- في انتظار المعتمد المسؤول",
        ["Couldn't load approvals waiting for you."] = "تعذّر تحميل الاعتمادات المنتظرة.",
        ["Approve this stage"] = "اعتمد هذه المرحلة",
        ["This stage was submitted and is waiting for its assigned approver's decision."] = "تم إرسال هذه المرحلة وهي في انتظار قرار المعتمد المسؤول عنها.",
        // Task Details: Task Attachments, shown before the review / approval actions.
        ["This task"] = "هذه المهمة",
        ["Task Attachments"] = "مرفقات المهمة",
        ["Files for this task only. Upload files from your device, or add a link (for example from Google Drive or Dropbox)."] = "ملفات هذه المهمة فقط. ارفع ملفات من جهازك، أو أضف رابطًا (مثلاً من Google Drive أو Dropbox).",
        ["File is larger than allowed"] = "الملف أكبر من المسموح",
        ["Storage is full"] = "مساحة التخزين ممتلئة",
        ["Upload files from this device"] = "رفع ملفات من الجهاز",
        ["\"{0}\" is larger than 100 MB. Add it as a link instead."] = "\"{0}\" أكبر من 100 ميجا. أضفه كرابط بدلًا من ذلك.",
        ["Last login"] = "آخر دخول",
        ["Signed in now"] = "داخل دلوقتي",
        ["Never logged in"] = "لم يدخل أبدًا",
        ["{0} logins (7 days: {1})"] = "{0} مرة دخول (آخر 7 أيام: {1})",
        ["No attachments on this task yet."] = "لا توجد مرفقات على هذه المهمة بعد.",
    };
}
