/// The three numbers every surface has to agree about.
///
/// The web, the Android app and the Windows client each enforce the PIN floor
/// and the idle lock. Three copies of a policy number is the same drift that
/// put a different menu on a phone than on the web, only smaller and easier to
/// miss: a phone that accepts four digits and a PC that insists on six is a
/// person locked out of one surface with the PIN that works on the other.
///
/// So they live here, in the package all three import, and nothing else may
/// declare them. The values are the owner's decisions, with their dates:
///
/// * [kPinFloor] - 4. Stated twice on 2026-12-17, with the cost known: four
///   digits is 10,000 guesses, which the attempt limiter slows for a person at
///   the keyboard and does not slow at all for someone holding the file. It is
///   a floor, not a policy about strong PINs, and it is not a security claim.
/// * [kIdleTimeout] - 5 minutes untouched puts the app back behind the PIN.
/// * [kSuspendGap] - a gap of 2 minutes or more between two activity ticks
///   means the machine was asleep or the process was suspended, and the app
///   locks even though no one was idle at the keyboard.
library;

/// The shortest PIN any surface accepts. Characters, not digits: the field
/// takes what the person types.
const int kPinFloor = 4;

/// How long the app may sit untouched before it locks itself.
const Duration kIdleTimeout = Duration(minutes: 5);

/// A gap this long between activity ticks is a suspend, not idleness.
const Duration kSuspendGap = Duration(minutes: 2);

/// Whether a card may be dragged between stages.
///
/// On, and it is still not a permission: it is the switch that lets the board
/// consult the template's roles. Moving a post is the server's rule, stated in
/// `move_post`: forward only by position, except a free run between the last
/// two template rows in either direction, with Published not included, and the
/// target must be an exact template name. The template payload carries that
/// rule as a `role` on every row - `work`, `review`, `publishing` - derived from
/// the same code path `move_post` enforces.
///
/// So the chain from a card lifting to a move being allowed is: this flag, then
/// a role the build understands, then a single review row and a single
/// publishing row in that order. Any of those missing means no publish steps,
/// which means no card lifts. The gate refuses by default: an absent role is an
/// absent answer, never the nearest guess, because a wrong guess here moves
/// someone's work into a column the server never agreed to.
const bool kBoardDragEnabled = true;
