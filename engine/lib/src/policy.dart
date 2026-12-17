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
