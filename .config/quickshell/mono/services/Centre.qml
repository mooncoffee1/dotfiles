//  mono :: ask the control centre for something
//
//  The bar and the centre are separate trees with no handle on each
//  other, so a bar item that wants to put you in front of the wifi list
//  says so here and the centre listens.
//
//  One signal rather than a property: this is an event, and a property
//  would have to be cleared afterwards or the next identical request
//  would not register as a change.

pragma Singleton
import Quickshell

Singleton {
    id: root

    //  "wifi" | "bluetooth" | "output" | "input"
    signal requested(string card)

    function show(card: string): void {
        root.requested(card);
    }
}
