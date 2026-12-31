import Quickshell
import Quickshell.Services.Pam
import QtQuick

// Checks a password with PAM, the same system that checks it when you log in.
// The password is only held for as long as it takes to hand over.
Scope {
    id: root

    readonly property bool checking: pam.active
    // Something went wrong other than the password
    property string trouble: ""

    signal right
    signal wrong

    property string pending: ""

    function check(password: string): void {
        if (password === "" || pam.active)
            return;
        trouble = "";
        pending = password;
        if (!pam.start())
            pending = "";
    }

    PamContext {
        id: pam
        configDirectory: Quickshell.shellPath("pam")
        config: "password"

        onPamMessage: {
            if (!responseRequired)
                return;
            const answer = root.pending;
            root.pending = "";
            respond(answer);
        }
        onCompleted: result => {
            root.pending = "";
            if (result === PamResult.Success) {
                root.right();
                return;
            }
            if (result === PamResult.Error)
                root.trouble = "Couldn't check your password";
            root.wrong();
        }
    }
}
