/// Who may act on a board card, from the role the server resolved at login.
///
/// The card data is already scoped by the server (each person receives only
/// the cards they may see), and the sync layer decides whether an action can
/// be performed at all. Neither of those says who the person is: the desktop
/// client used to offer every role the same card, and the owner could not be
/// told apart from a designer (worker 6, 2026-12-19). This is the missing
/// half - the same split the web shows today:
///
/// * owner, operations manager, operations coordinator: assign, move, return
///   to work, delete.
/// * account manager: assign and move the cards of the projects they own.
///   Every project in an account manager's picker is one they own, because the
///   server's project list only returns those.
/// * team leader and team member: the card is read-only. The team leader's
///   rule is view only, in his own words (memory: gempire-erp-rules, Dec 5 and
///   Dec 6).
///
/// A missing role is an absent answer: no tier means no action, never the
/// nearest guess.
library;

class BoardRoleGate {
  const BoardRoleGate({required this.tier, required this.coordinatorPlus});

  /// The signed-in person's canonical tier, as the server resolved it.
  final String? tier;

  /// Coordinator and above (or a technical administrator), already resolved by
  /// the app state from the same login reply.
  final bool coordinatorPlus;

  static const _accountManager = 'account_manager';

  bool get isManagement => coordinatorPlus;

  /// The account manager of the project: assign and move, nothing else.
  bool get isAccountManager => tier == _accountManager;

  /// Assign and Move.
  bool get canAssign => isManagement || isAccountManager;

  bool get canMove => canAssign;

  /// The "+" that writes a new content card.
  bool get canCreateContent => canAssign;

  /// Return to work and Delete stay with management.
  bool get canReturnOrDelete => isManagement;

  /// True when this person may change anything on a card at all.
  bool get canWorkACard => canAssign;
}
