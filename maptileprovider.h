#ifndef MAPTILEPROVIDER_H
#define MAPTILEPROVIDER_H

#include <QCache>
#include <QHash>
#include <QImage>
#include <QList>
#include <QMutex>
#include <QNetworkAccessManager>
#include <QObject>
#include <QPointer>
#include <QQuickAsyncImageProvider>
#include <QQuickImageResponse>
#include <QQueue>
#include <QString>
#include <QtQmlIntegration>

#include <functional>

class QQmlEngine;
class QJSEngine;

/*!
    Một yêu cầu ảnh ô bản đồ. Được tạo ở luồng đọc ảnh của Qt Quick; ảnh được
    giao lại bằng queued call để tín hiệu finished() luôn phát đúng luồng.
*/
class MapTileResponse : public QQuickImageResponse
{
    Q_OBJECT
public:
    QQuickTextureFactory *textureFactory() const override;
    static void deliver(MapTileResponse *response, const QImage &image);

private:
    QImage m_image;
};

/*!
    Kho ô bản đồ (slippy map) có lưu đệm: RAM (LRU) + ổ cứng (offline).
    Chỉ luồng GUI được phép đụng tới QNetworkAccessManager; luồng đọc ảnh chỉ
    đọc RAM/đĩa rồi chuyển yêu cầu tải mạng sang luồng GUI.
*/
class MapTileCache : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(MapCache)
    QML_SINGLETON

    Q_PROPERTY(int cachedTiles READ cachedTiles NOTIFY cacheStatsChanged)
    Q_PROPERTY(bool prefetching READ prefetching NOTIFY prefetchChanged)
    Q_PROPERTY(int prefetchProgress READ prefetchProgress NOTIFY prefetchChanged)
    Q_PROPERTY(int retryToken READ retryToken NOTIFY retryTokenChanged)

public:
    explicit MapTileCache(QObject *parent = nullptr);

    static MapTileCache *instance();
    static MapTileCache *create(QQmlEngine *qmlEngine, QJSEngine *jsEngine);

    int cachedTiles() const { return m_cachedTiles; }
    bool prefetching() const { return m_prefetching; }
    int prefetchProgress() const;
    int retryToken() const { return m_retryToken; }

    Q_INVOKABLE void refreshTiles();
    Q_INVOKABLE void prefetchArea(double lat, double lon, int currentZoom, const QString &style);

    // Gọi được từ luồng đọc ảnh (có khóa / chỉ đọc).
    bool findRam(const QString &key, QImage *out);
    bool loadDisk(const QString &style, int z, int x, int y, QImage *out);
    static QString tileKey(const QString &style, int z, int x, int y);
    static bool validStyle(const QString &style);

    // Chỉ gọi trên luồng GUI.
    void fetchNetworkTile(QPointer<MapTileResponse> response, const QString &style, int z, int x, int y);

signals:
    void cacheStatsChanged();
    void prefetchChanged();
    void retryTokenChanged();

private:
    using DoneFn = std::function<void(const QImage &, bool)>;

    QString diskPath(const QString &style, int z, int x, int y) const;
    QStringList urlsFor(const QString &style, int z, int x, int y) const;
    void download(const QStringList &urls, int index, const QString &style, int z, int x, int y, DoneFn done);
    void storeTile(const QString &style, int z, int x, int y, const QByteArray &data, const QImage &image);
    void insertRam(const QString &key, const QImage &image);
    void countExistingTiles();
    void pumpPrefetch();
    void finishPrefetch();

    struct TileId {
        QString style;
        int z = 0;
        int x = 0;
        int y = 0;
    };

    QNetworkAccessManager m_nam;
    QString m_root;
    QMutex m_ramMutex;
    QCache<QString, QImage> m_ram;
    QHash<QString, QList<QPointer<MapTileResponse>>> m_inflight;

    QQueue<TileId> m_prefetchQueue;
    int m_prefetchActive = 0;
    int m_prefetchTotal = 0;
    int m_prefetchDone = 0;
    bool m_prefetching = false;

    int m_cachedTiles = 0;
    int m_retryToken = 0;
};

/*! image://maptile/<style>/<z>/<x>/<y>[?r=token] */
class MapTileProvider : public QQuickAsyncImageProvider
{
public:
    QQuickImageResponse *requestImageResponse(const QString &id, const QSize &requestedSize) override;
};

#endif // MAPTILEPROVIDER_H
