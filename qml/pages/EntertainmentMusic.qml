pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Dialogs
import QtMultimedia
import EBoatHMI

/*! Trình phát thuyết minh du lịch lòng hồ Trị An & nhạc offline chuẩn CardFrame. */
Item {
    id: root

    signal backRequested()

    MediaPlayer {
        id: musicPlayer
        audioOutput: AudioOutput { volume: 1.0 }
    }

    FileDialog {
        id: audioDialog
        title: qsTr("Chọn file thuyết minh / nhạc")
        fileMode: FileDialog.OpenFile
        nameFilters: [
            qsTr("Âm thanh (*.mp3 *.wav *.flac *.m4a *.aac *.ogg *.wma)"),
            qsTr("Tất cả (*.*)")
        ]
        onAccepted: {
            musicPlayer.source = selectedFile
            musicPlayer.play()
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 10
        radius: 10
        border.width: 1
        border.color: Theme.alpha(Theme.green, 0.40)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0F2637" }
            GradientStop { position: 1.0; color: "#0A1B28" }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: 2
            radius: 1
            color: Theme.alpha(Theme.green, 0.55)
        }

        Column {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 16

            Row {
                spacing: 12

                Rectangle {
                    width: 42
                    height: 36
                    radius: 8
                    color: Theme.alpha(Theme.cyan, 0.14)
                    border.width: 1
                    border.color: Theme.alpha(Theme.cyan, 0.45)

                    HmiIcon {
                        anchors.centerIn: parent
                        name: "arrowLeft"
                        tint: Theme.cyan
                        width: 18
                        height: 18
                    }

                    MouseArea { anchors.fill: parent; onClicked: root.backRequested() }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: qsTr("THUYẾT MINH DU LỊCH & NHẠC OFFLINE")
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        font.bold: true
                    }

                    Text {
                        text: qsTr("Hoạt động độc lập trên tàu — không phụ thuộc sóng 4G lòng hồ")
                        color: Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 168
                radius: 10
                color: "#07141F"
                border.width: 1
                border.color: Theme.alpha(Theme.green, 0.32)

                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    width: parent.width - 40

                    Rectangle {
                        width: 54
                        height: 54
                        radius: 27
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Theme.alpha(Theme.green, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.green, 0.45)

                        HmiIcon {
                            anchors.centerIn: parent
                            name: "music"
                            tint: Theme.green
                            width: 26
                            height: 26
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        text: musicPlayer.source.toString().length > 0
                              ? musicPlayer.source.toString().split("/").pop().split("\\").pop()
                              : qsTr("Chưa chọn bản thu thuyết minh / nhạc nền")
                        color: Theme.cardValue
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: musicPlayer.playbackState === MediaPlayer.PlayingState
                              ? qsTr("● Đang phát âm thanh")
                              : (musicPlayer.playbackState === MediaPlayer.PausedState
                                 ? qsTr("❚❚ Đang tạm dừng") : qsTr("Sẵn sàng phát file nội bộ"))
                        color: musicPlayer.playbackState === MediaPlayer.PlayingState ? Theme.green : Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                    }
                }
            }

            Row {
                spacing: 12
                anchors.horizontalCenter: parent.horizontalCenter

                Rectangle {
                    width: 156
                    height: 46
                    radius: 8
                    color: Theme.alpha(Theme.cyan, 0.16)
                    border.width: 1
                    border.color: Theme.cyan

                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        HmiIcon { name: "search"; tint: Theme.cyan; width: 17; height: 17 }
                        Text {
                            text: qsTr("CHỌN FILE ÂM THANH")
                            color: Theme.cyan
                            font.family: Theme.fontFamily
                            font.bold: true
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea { anchors.fill: parent; onClicked: audioDialog.open() }
                }

                Rectangle {
                    width: 140
                    height: 46
                    radius: 8
                    color: Theme.alpha(Theme.green, 0.16)
                    border.width: 1
                    border.color: Theme.green
                    opacity: musicPlayer.source.toString().length > 0 ? 1.0 : 0.4

                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        HmiIcon {
                            name: musicPlayer.playbackState === MediaPlayer.PlayingState ? "pause" : "play"
                            tint: Theme.green
                            width: 17
                            height: 17
                        }
                        Text {
                            text: musicPlayer.playbackState === MediaPlayer.PlayingState
                                  ? qsTr("TẠM DỪNG") : qsTr("PHÁT")
                            color: Theme.green
                            font.family: Theme.fontFamily
                            font.bold: true
                            font.pixelSize: 12
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: musicPlayer.source.toString().length > 0
                        onClicked: {
                            if (musicPlayer.playbackState === MediaPlayer.PlayingState)
                                musicPlayer.pause()
                            else
                                musicPlayer.play()
                        }
                    }
                }

                Rectangle {
                    width: 104
                    height: 46
                    radius: 8
                    color: Theme.alpha(Theme.textSecondary, 0.14)
                    border.width: 1
                    border.color: Theme.alpha(Theme.textSecondary, 0.45)

                    Text {
                        anchors.centerIn: parent
                        text: qsTr("DỪNG")
                        color: Theme.cardLabel
                        font.family: Theme.fontFamily
                        font.bold: true
                        font.pixelSize: 12
                    }

                    MouseArea { anchors.fill: parent; onClicked: musicPlayer.stop() }
                }
            }
        }
    }
}
