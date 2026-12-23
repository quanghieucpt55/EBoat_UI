#ifndef DISPLAYBRIGHTNESS_H
#define DISPLAYBRIGHTNESS_H

#include <QObject>
#include <QtQmlIntegration>

class QQmlEngine;
class QJSEngine;

/*!
    Độ sáng màn hình HMI (10–100%).

    Trên Windows: thử WMI (panel nhúng) rồi DDC/CI (SetMonitorBrightness).
    Nếu phần cứng không hỗ trợ → làm mờ bằng overlay phần mềm (overlayOpacity).
*/
class DisplayBrightness : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(DisplayBrightness)
    QML_SINGLETON

    Q_PROPERTY(int level READ level WRITE setLevel NOTIFY levelChanged)
    Q_PROPERTY(int minimum READ minimum CONSTANT)
    Q_PROPERTY(int maximum READ maximum CONSTANT)
    Q_PROPERTY(bool hardwareControl READ hardwareControl NOTIFY hardwareControlChanged)
    Q_PROPERTY(qreal overlayOpacity READ overlayOpacity NOTIFY overlayOpacityChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)

public:
    static DisplayBrightness *instance();
    static DisplayBrightness *create(QQmlEngine *engine, QJSEngine *jsEngine);

    int level() const { return m_level; }
    void setLevel(int value);

    int minimum() const { return 10; }
    int maximum() const { return 100; }

    bool hardwareControl() const { return m_hardwareControl; }
    qreal overlayOpacity() const { return m_overlayOpacity; }
    QString statusText() const { return m_statusText; }

    Q_INVOKABLE void nudge(int delta);

signals:
    void levelChanged();
    void hardwareControlChanged();
    void overlayOpacityChanged();
    void statusTextChanged();

private:
    explicit DisplayBrightness(QObject *parent = nullptr);

    void apply(int value);
    bool tryApplyHardware(int value);
    void updateOverlay(int value, bool hardwareOk);
    void setStatus(const QString &text);

    int m_level = 100;
    bool m_hardwareControl = false;
    qreal m_overlayOpacity = 0.0;
    QString m_statusText;
};

#endif // DISPLAYBRIGHTNESS_H
