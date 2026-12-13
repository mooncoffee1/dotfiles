//  mono :: text
//
//  Every label in the shell goes through here, so changing the font in
//  Config changes all of it.

import QtQuick
import qs.config

Text {
    font.family: Config.fontFamily
    font.pixelSize: Config.fontSize
    font.weight: Config.fontWeight
    font.letterSpacing: Config.fontSpacing
    color: Theme.fg
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
}
