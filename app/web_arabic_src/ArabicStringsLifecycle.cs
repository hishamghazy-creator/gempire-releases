namespace Gempire.Web.Localization;

// Work Lifecycle Mega Batch (2026-10-02): submit / approve / request changes /
// assign / review / publish across Work Station, Task Details, the Task
// workspace, the Approval and Publishing Stations. Loc.T looks here after the
// other ArabicStrings* maps.
public static class ArabicStringsLifecycle
{
    public static readonly Dictionary<string, string> Map = new(StringComparer.Ordinal)
    {
        // Subtask / work-record actions
        ["✓ Done / Submit for approval"] = "✓ تم / إرسال للموافقة",
        ["Sent for review."] = "تم الإرسال للمراجعة.",
        ["✓ Done / Submit for review"] = "✓ تم / إرسال للمراجعة",
        ["✓ Approve & Move to Next Stage"] = "✓ اعتماد ونقل للمرحلة التالية",
        ["✓ Approve"] = "✓ اعتماد",
        ["🔄 Request changes"] = "🔄 طلب تعديلات",
        ["🚀 Publish"] = "🚀 نشر",
        ["⏳ Waiting for approval"] = "⏳ في انتظار الموافقة",
        ["✓ Approved"] = "✓ معتمد",
        ["✓ Completed"] = "✓ مكتمل",
        ["🔄 Changes requested"] = "🔄 مطلوب تعديلات",
        ["In progress"] = "قيد التنفيذ",
        ["Cancellation pending"] = "الإلغاء قيد الانتظار",
        ["Note for the approver (optional)"] = "ملاحظة للمعتمد (اختياري)",
        ["Submitted. Waiting for the assigned approver's decision."] = "تم الإرسال. في انتظار قرار المعتمد المسؤول.",
        ["Saved on this device. It will be sent for approval when you are back online -- it is not under review yet."] = "اتحفظ على الجهاز ده. هيتبعت للموافقة أول ما ترجع أونلاين -- لسه مش في المراجعة.",
        ["What needs to change? (optional)"] = "إيه اللي محتاج يتعدل؟ (اختياري)",
        ["Send back to the performer"] = "إرجاع للمنفّذ",
        ["Sending..."] = "جارٍ الإرسال...",
        ["Sent back. The Subtask is with its performer again and must be resubmitted."] = "تم الإرجاع. المهمة الفرعية رجعت لمنفّذها ولازم تتبعت تاني.",
        ["Request reopen"] = "طلب إعادة فتح",
        ["Why should it be reopened?"] = "ليه محتاجة تتفتح تاني؟",
        ["Reopen requested -- waiting for the approver's decision."] = "تم طلب إعادة الفتح -- في انتظار قرار المعتمد.",

        // Next required action (Task Details)
        ["Submit your work for approval"] = "ابعت شغلك للموافقة",
        ["When the work is done, press \"✓ Done / Submit for approval\". It goes to the assigned approver; nothing is final until they approve it."] = "لما الشغل يخلص، اضغط \"✓ تم / إرسال للموافقة\". هيروح للمعتمد المسؤول، ومفيش حاجة نهائية قبل ما يعتمده.",
        ["When the work is done, press \"✓ Done / Submit for review\". It goes to the assigned approver; nothing is final until they approve it."] = "لما الشغل يخلص، اضغط \"✓ تم / إرسال للمراجعة\". هيروح للمعتمد المسؤول، ومفيش حاجة نهائية قبل ما يعتمده.",
        ["Waiting for approval"] = "في انتظار الموافقة",
        ["Your work was submitted and is waiting for the assigned approver's decision."] = "شغلك اتبعت وفي انتظار قرار المعتمد المسؤول.",
        ["Approved -- this stage is done"] = "معتمد -- المرحلة دي خلصت",
        ["This Subtask was approved. The work continues in the next stage; publishing happens with its Task."] = "المهمة الفرعية دي اتعتمدت. الشغل بيكمل في المرحلة اللي بعدها، والنشر بيتم مع المهمة الأساسية.",
        ["Revise and resubmit"] = "عدّل وأعد الإرسال",
        ["Changes were requested. Update the work, then press \"✓ Done / Submit for approval\" again."] = "مطلوب تعديلات. عدّل الشغل وبعدين اضغط \"✓ تم / إرسال للموافقة\" تاني.",
        ["Changes were requested. Update the work, then press \"✓ Done / Submit for review\" again."] = "مطلوب تعديلات. عدّل الشغل وبعدين اضغط \"✓ تم / إرسال للمراجعة\" تاني.",
        ["This task was rejected. You can request a reopen to work on it again."] = "المهمة اترفضت. ممكن تطلب إعادة فتح عشان تشتغل عليها تاني.",
        ["Why you can't submit yet:"] = "ليه مش هتقدر تبعت دلوقتي:",

        // Comments and attachments wording
        ["Comments and Attachments"] = "التعليقات والمرفقات",
        ["Attachments"] = "المرفقات",
        ["Add a link to the file (for example from Google Drive or Dropbox) so everyone on the task can open it."] = "ضيف لينك الملف (مثلاً من Google Drive أو Dropbox) عشان كل اللي على المهمة يقدروا يفتحوه.",

        // Work Station
        ["Your work"] = "شغلك",
        ["Subtasks assigned to you"] = "المهام الفرعية المسندة إليك",
        ["Nothing is assigned to you right now."] = "مفيش حاجة مسندة ليك دلوقتي.",
        ["Couldn't load your work."] = "تعذّر تحميل شغلك.",
        ["Assign to your team"] = "إسناد لفريقك",
        ["Subtasks routed to you as Team Leader"] = "مهام فرعية محوّلة ليك كقائد فريق",
        ["Choose a team member"] = "اختار عضو من الفريق",
        ["Assign"] = "إسناد",
        ["Assigned."] = "تم الإسناد.",
        ["Tasks waiting for you"] = "مهام في انتظارك",
        ["Task-level steps"] = "خطوات على مستوى المهمة",
        ["Nothing is waiting for you at the Task level."] = "مفيش حاجة مستنياك على مستوى المهام.",
        ["Submit plan for review"] = "إرسال الخطة للمراجعة",
        ["✓ Approve plan"] = "✓ اعتماد الخطة",
        ["Return to AM"] = "إرجاع لمدير الحساب",
        ["Task:"] = "المهمة:",
        ["{0} of {1} subtasks approved"] = "{0} من {1} مهام فرعية معتمدة",
        ["Draft -- not yet sent for Coordinator review"] = "مسودة -- لسه متبعتتش لمراجعة المنسق",
        ["Waiting for Coordinator review"] = "في انتظار مراجعة المنسق",
        ["Every subtask is approved -- send it for approval"] = "كل المهام الفرعية معتمدة -- ابعتها للموافقة",
        ["At the Approval Station"] = "في محطة الاعتماد",
        ["Approved -- ready to publish"] = "معتمدة -- جاهزة للنشر",
        ["Done."] = "تم.",

        // Task workspace (PostWorkspace)
        ["Department Team Leader"] = "قائد فريق القسم",
        ["The Subtask goes to this department's Team Leader, who assigns the team member."] = "المهمة الفرعية بتروح لقائد فريق القسم ده، وهو اللي بيسند عضو الفريق.",
        ["This department has no Team Leader yet -- ask Management to assign it directly."] = "القسم ده مفيهوش قائد فريق لسه -- اطلب من الإدارة تسندها مباشرة.",
        ["Management can assign a team member directly; their Team Leader is informed."] = "الإدارة تقدر تسند لعضو الفريق مباشرة، وقائد فريقه بيتبلّغ.",
        ["Waiting for Coordinator review. Subtasks can be planned now; the team starts once the Coordinator approves the plan."] = "في انتظار مراجعة المنسق. ممكن تخطط المهام الفرعية دلوقتي، والفريق يبدأ لما المنسق يعتمد الخطة.",
        ["Draft. Send it for Coordinator review when the plan is ready."] = "مسودة. ابعتها لمراجعة المنسق لما الخطة تجهز.",
        ["Sent for Coordinator review."] = "اتبعتت لمراجعة المنسق.",
        ["Plan approved -- the team can start."] = "الخطة اتعتمدت -- الفريق يقدر يبدأ.",
        ["Returned to the Account Manager as a draft."] = "رجعت لمدير الحساب كمسودة.",
        ["At the Approval Station -- subtasks are frozen until it is decided."] = "في محطة الاعتماد -- المهام الفرعية متجمدة لحد ما يتاخد قرار.",
        ["Approved -- waiting at the Publishing Station."] = "معتمدة -- مستنية في محطة النشر.",
        ["Published -- this Task and all its subtasks are closed."] = "اتنشرت -- المهمة دي وكل مهامها الفرعية اتقفلت.",
        ["Approval decision required"] = "مطلوب قرار اعتماد",
        ["✓ Done / Send for approval"] = "✓ تم / إرسال للموافقة",
        ["Sent to the Approval Station."] = "اتبعتت لمحطة الاعتماد.",
        ["Review plan"] = "مراجعة الخطة",

        // §29 Subtask added after the plan was approved
        ["Waiting for Coordinator approval"] = "في انتظار موافقة المنسق",
        ["✓ Approve the addition"] = "✓ اعتماد الإضافة",
        ["Reject the addition"] = "رفض الإضافة",
        ["Addition approved -- the Subtask can start."] = "اتعتمدت الإضافة -- المهمة الفرعية تقدر تبدأ.",
        ["Addition rejected -- the Subtask was cancelled."] = "اترفضت الإضافة -- المهمة الفرعية اتلغت.",
        ["Review added Subtasks"] = "مراجعة المهام الفرعية المضافة",
        ["A Subtask was added after the plan was approved"] = "اتضافت مهمة فرعية بعد اعتماد الخطة",

        // Approval / Publishing Station
        ["Waiting for Coordinator review"] = "في انتظار مراجعة المنسق",
        ["New Tasks created by Account Managers start here; approving the plan lets the team start."] = "المهام الجديدة اللي بيعملها مديرو الحسابات بتبدأ هنا؛ اعتماد الخطة بيخلي الفريق يبدأ.",
        ["Nothing is waiting for Coordinator review."] = "مفيش حاجة مستنية مراجعة المنسق.",
        ["Return to AM (needs changes)"] = "إرجاع لمدير الحساب (محتاجة تعديلات)",
        ["Returned to the Account Manager."] = "رجعت لمدير الحساب.",
        ["Published. The Task and every Subtask are now closed."] = "تم النشر. المهمة وكل مهامها الفرعية اتقفلت.",
    };
}
