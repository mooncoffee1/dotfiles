import qs.config
import qs.components
import qs.services

BarItem {
    visible: RefreshRate.rate > 0
    onClicked: RefreshRate.toggle()
    MonoText {
        text: RefreshRate.rate + "HZ"
        color: Theme.fgDim
    }
}
