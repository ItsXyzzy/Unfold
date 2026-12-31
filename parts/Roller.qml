import QtQuick

// Turns scrolling into whole steps. Mice send one big step at a time,
// touchpads send lots of tiny ones, so the small ones get added up.
QtObject {
    id: root

    property real sum: 0

    signal stepped(by: int)

    function roll(steps: real): void {
        sum += steps;
        const whole = Math.trunc(sum);
        if (whole !== 0) {
            sum -= whole;
            stepped(whole);
        }
    }
}
