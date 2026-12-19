/// When the app should put itself back behind the PIN.
///
/// Two different events, one decision:
///
///   * nobody has touched the machine for [timeout] (the office case: someone
///     walks away and leaves the board on screen);
///   * the process was not running for a while, which on a laptop means the lid
///     was closed or the machine slept (the clock moved much further than the
///     tick interval).
///
/// Kept out of `AppState` so both rules can be tested with a clock instead of a
/// five-minute wait.
library;

class IdleLock {
  IdleLock({
    this.timeout = const Duration(minutes: 5),
    this.suspendGap = const Duration(minutes: 2),
  });

  /// How long without activity before locking. Not final: the settings page
  /// sets it from the person's own choice (متوقف / 1..60 دقيقة) and the next
  /// tick reads the new value. Zero or negative means the idle rule is off and
  /// only the moon button, the window losing focus, or a suspended process
  /// locks the screen.
  Duration timeout;

  /// A tick that arrives later than this means the process was suspended, not
  /// that the timer was slow. It is checked before [timeout] so a machine that
  /// slept for an hour locks on the first tick after waking.
  final Duration suspendGap;

  DateTime? _lastActivity;
  DateTime? _lastTick;

  /// Arms the lock. Called when the database is opened with a good PIN.
  void start(DateTime now) {
    _lastActivity = now;
    _lastTick = now;
  }

  void noteActivity(DateTime now) {
    _lastActivity = now;
  }

  /// True when the app should lock now. Also advances the tick clock, so it
  /// must be called exactly once per tick.
  bool tick(DateTime now) {
    final lastTick = _lastTick;
    final lastActivity = _lastActivity;
    if (lastActivity == null) return false;
    _lastTick = now;

    if (timeout <= Duration.zero) return false;
    // A process that slept locks whatever the idle choice says: the lid was
    // closed and the machine was away, which is the case this rule is for.
    if (lastTick != null && now.difference(lastTick) > suspendGap) {
      return true;
    }
    // The person chose "متوقف": only the moon button and the window going
    // away lock it, and the idle rule stays quiet.
    if (timeout <= Duration.zero) return false;
    return now.difference(lastActivity) >= timeout;
  }
}
