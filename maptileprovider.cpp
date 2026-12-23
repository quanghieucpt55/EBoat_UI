#include "maptileprovider.h"

#include <QBuffer>
#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJSEngine>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QQmlEngine>
#include <QQuickTextureFactory>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QtMath>

#include <algorithm>
#include <cmath>

namespace {

constexpr double kPi = 3.14159265358979323846;
constexpr int kMaxZoom = 19;
constexpr int kRamTiles = 160;
constexpr int kPrefetchParallel = 2;
constexpr qint64 kMaxCacheBytes = 250LL * 1024 * 1024;
constexpr qint64 kTargetCacheBytes = 200LL * 1024 * 1024;
constexpr int kMaxTileFiles = 4000;
constexpr int kTargetTileFiles = 3400;

struct CacheEntry {
    QString path;
    qint64 size = 0;
    qint64 mtimeMs = 0;
};

// Quét cache trên đĩa; vượt trần dung lượng/số ô thì xóa các ô cũ nhất trước.
int scanAndPruneCache(const QString &root)
{
    QList<CacheEntry> entries;
    qint64 totalBytes = 0;
    QDirIterator it(root, { QStringLiteral("*.tile") }, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        it.next();
        const QFileInfo info = it.fileInfo();
        entries.append({ info.absoluteFilePath(), info.size(), info.lastModified().toMSecsSinceEpoch() });
        totalBytes += info.size();
    }
    int count = int(entries.size());
    if (totalBytes <= kMaxCacheBytes && count <= kMaxTileFiles)
        return count;

    std::sort(entries.begin(), entries.end(), [](const CacheEntry &a, const CacheEntry &b) {
        return a.mtimeMs < b.mtimeMs;
    });
    for (const CacheEntry &entry : std::as_const(entries)) {
        if (totalBytes <= kTargetCacheBytes && count <= kTargetTileFiles)
            break;
        if (QFile::remove(entry.path)) {
            totalBytes -= entry.size;
            --count;
        }
    }
    return count;
}

QImage transparentTile()
{
    QImage image(1, 1, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    return image;
}

void lonLatToTile(double lat, double lon, int z, int &x, int &y)
{
    const double n = std::pow(2.0, z);
    x = int(std::floor((lon + 180.0) / 360.0 * n));
    const double latRad = qDegreesToRadians(qBound(-85.0511, lat, 85.0511));
    y = int(std::floor((1.0 - std::asinh(std::tan(latRad)) / kPi) / 2.0 * n));
    const int maxIndex = int(n) - 1;
    x = qBound(0, x, maxIndex);
    y = qBound(0, y, maxIndex);
}

// Đổi ô OSM/Esri sáng thành hải đồ tối: đảo sáng + giữ nguyên tông màu,
// nước đậm xanh biển, đất xanh than — chữ vẫn sáng, dễ đọc ban đêm.
QImage toMarineDarkChart(const QImage &src)
{
    QImage img = src.convertToFormat(QImage::Format_ARGB32);
    for (int y = 0; y < img.height(); ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(img.scanLine(y));
        for (int x = 0; x < img.width(); ++x) {
            const int a = qAlpha(line[x]);
            const int r = qRed(line[x]);
            const int g = qGreen(line[x]);
            const int b = qBlue(line[x]);
            const bool water = (b > r + 18 && b >= g);
            const int hi = std::max({ r, g, b });
            const int lo = std::min({ r, g, b });
            int dr = 255 - hi - lo + r;
            int dg = 255 - hi - lo + g;
            int db = 255 - hi - lo + b;
            if (water) {
                dr = dr * 45 / 100 + 6;
                dg = dg * 60 / 100 + 18;
                db = db * 72 / 100 + 30;
            } else if (hi > 180) {
                dr = dr * 80 / 100 + 6;
                dg = dg * 85 / 100 + 14;
                db = db * 90 / 100 + 24;
            }
            dr = std::clamp(dr, 0, 255);
            dg = std::clamp(dg, 0, 255);
            db = std::clamp(db, 0, 255);
            line[x] = qRgba(dr, dg, db, a);
        }
    }
    return img.convertToFormat(QImage::Format_ARGB32_Premultiplied);
}

} // namespace

// ───────────────────────────── MapTileResponse ─────────────────────────────

QQuickTextureFactory *MapTileResponse::textureFactory() const
{
    return QQuickTextureFactory::textureFactoryForImage(m_image);
}

void MapTileResponse::deliver(MapTileResponse *response, const QImage &image)
{
    if (!response)
        return;
    QMetaObject::invokeMethod(response, [response, image]() {
        response->m_image = image;
        emit response->finished();
    }, Qt::QueuedConnection);
}

// ────────────────────────────── MapTileCache ───────────────────────────────

MapTileCache::MapTileCache(QObject *parent)
    : QObject(parent)
    , m_ram(kRamTiles)
{
    QString base = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    if (base.isEmpty())
        base = QCoreApplication::applicationDirPath();
    m_root = base + QStringLiteral("/map_tiles");
    QDir().mkpath(m_root);

    QTimer::singleShot(300, this, &MapTileCache::countExistingTiles);
}

MapTileCache *MapTileCache::instance()
{
    static MapTileCache *cache = nullptr;
    if (!cache)
        cache = new MapTileCache(QCoreApplication::instance());
    return cache;
}

MapTileCache *MapTileCache::create(QQmlEngine *, QJSEngine *)
{
    MapTileCache *cache = instance();
    QJSEngine::setObjectOwnership(cache, QJSEngine::CppOwnership);
    return cache;
}

int MapTileCache::prefetchProgress() const
{
    if (m_prefetchTotal <= 0)
        return 0;
    return qBound(0, m_prefetchDone * 100 / m_prefetchTotal, 100);
}

void MapTileCache::refreshTiles()
{
    ++m_retryToken;
    emit retryTokenChanged();
}

QString MapTileCache::tileKey(const QString &style, int z, int x, int y)
{
    return style + QLatin1Char('/') + QString::number(z) + QLatin1Char('/')
           + QString::number(x) + QLatin1Char('/') + QString::number(y);
}

bool MapTileCache::validStyle(const QString &style)
{
    return style == QLatin1String("dark") || style == QLatin1String("street")
           || style == QLatin1String("satellite") || style == QLatin1String("labels");
}

QString MapTileCache::diskPath(const QString &style, int z, int x, int y) const
{
    return m_root + QLatin1Char('/') + tileKey(style, z, x, y) + QStringLiteral(".tile");
}

QStringList MapTileCache::urlsFor(const QString &style, int z, int x, int y) const
{
    static const char subdomains[] = "abcd";
    const QString sub = QString(QLatin1Char(subdomains[(x + y) & 3]));
    const QString zxy = QStringLiteral("%1/%2/%3").arg(z).arg(x).arg(y);
    Q_UNUSED(sub)
    const QString osm = QStringLiteral("https://tile.openstreetmap.org/") + zxy + QStringLiteral(".png");
    // Esri dùng thứ tự {z}/{y}/{x}
    const QString esriPath = QStringLiteral("%1/%2/%3").arg(z).arg(y).arg(x);
    const QString esriStreet = QStringLiteral("https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/") + esriPath;

    if (style == QLatin1String("dark") || style == QLatin1String("street"))
        return { osm, esriStreet };
    if (style == QLatin1String("labels")) {
        return { QStringLiteral("https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/") + esriPath,
                 QStringLiteral("https://services.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/") + esriPath };
    }
    if (style == QLatin1String("satellite"))
        return { QStringLiteral("https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/") + esriPath };
    return {};
}

bool MapTileCache::findRam(const QString &key, QImage *out)
{
    QMutexLocker lock(&m_ramMutex);
    const QImage *image = m_ram.object(key);
    if (!image)
        return false;
    *out = *image;
    return true;
}

void MapTileCache::insertRam(const QString &key, const QImage &image)
{
    QMutexLocker lock(&m_ramMutex);
    m_ram.insert(key, new QImage(image), 1);
}

bool MapTileCache::loadDisk(const QString &style, int z, int x, int y, QImage *out)
{
    QFile file(diskPath(style, z, x, y));
    if (!file.open(QIODevice::ReadOnly))
        return false;
    QImage image;
    if (!image.loadFromData(file.readAll()))
        return false;
    *out = image.convertToFormat(QImage::Format_ARGB32_Premultiplied);
    insertRam(tileKey(style, z, x, y), *out);
    return true;
}

void MapTileCache::storeTile(const QString &style, int z, int x, int y,
                             const QByteArray &data, const QImage &image)
{
    const QString path = diskPath(style, z, x, y);
    const bool existed = QFileInfo::exists(path);
    QDir().mkpath(QFileInfo(path).absolutePath());
    QSaveFile file(path);
    if (file.open(QIODevice::WriteOnly)) {
        file.write(data);
        if (file.commit() && !existed) {
            ++m_cachedTiles;
            emit cacheStatsChanged();
        }
    }
    insertRam(tileKey(style, z, x, y), image);
}

void MapTileCache::download(const QStringList &urls, int index, const QString &style,
                            int z, int x, int y, DoneFn done)
{
    if (index >= urls.size()) {
        done(QImage(), false);
        return;
    }

    QNetworkRequest request{ QUrl(urls.at(index)) };
    request.setHeader(QNetworkRequest::UserAgentHeader,
                      QStringLiteral("EBoatHMI/1.0 (Marine Navigation Display; Qt6; +https://openstreetmap.org)"));
    request.setTransferTimeout(8000);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute,
                         QNetworkRequest::NoLessSafeRedirectPolicy);

    QNetworkReply *reply = m_nam.get(request);
    connect(reply, &QNetworkReply::finished, this,
            [this, reply, urls, index, style, z, x, y, done]() {
        reply->deleteLater();
        QImage image;
        QByteArray data;
        bool ok = false;
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (reply->error() == QNetworkReply::NoError && status == 200) {
            data = reply->readAll();
            if (data.size() > 64 && image.loadFromData(data))
                ok = true;
        }
        if (ok) {
            image = image.convertToFormat(QImage::Format_ARGB32_Premultiplied);
            if (style == QLatin1String("dark")) {
                // Lưu luôn ô đã chỉnh tông hải đồ tối vào cache để offline hiển thị y hệt.
                image = toMarineDarkChart(image);
                data.clear();
                QBuffer buffer(&data);
                buffer.open(QIODevice::WriteOnly);
                image.save(&buffer, "PNG");
            }
            storeTile(style, z, x, y, data, image);
            done(image, true);
        } else {
            download(urls, index + 1, style, z, x, y, done);
        }
    });
}

void MapTileCache::fetchNetworkTile(QPointer<MapTileResponse> response, const QString &style,
                                    int z, int x, int y)
{
    const QString key = tileKey(style, z, x, y);
    auto existing = m_inflight.find(key);
    if (existing != m_inflight.end()) {
        existing->append(response);
        return;
    }
    m_inflight.insert(key, { response });

    download(urlsFor(style, z, x, y), 0, style, z, x, y,
             [this, key](const QImage &image, bool ok) {
        const QList<QPointer<MapTileResponse>> waiters = m_inflight.take(key);
        const QImage result = ok ? image : transparentTile();
        for (const QPointer<MapTileResponse> &waiter : waiters) {
            if (waiter)
                MapTileResponse::deliver(waiter.data(), result);
        }
    });
}

void MapTileCache::countExistingTiles()
{
    const int count = scanAndPruneCache(m_root);
    if (count != m_cachedTiles) {
        m_cachedTiles = count;
        emit cacheStatsChanged();
    }
}

void MapTileCache::prefetchArea(double lat, double lon, int /*currentZoom*/, const QString &style)
{
    if (m_prefetching || !validStyle(style) || style == QLatin1String("labels"))
        return;

    QStringList styles{ style };
    if (style == QLatin1String("satellite"))
        styles << QStringLiteral("labels");

    m_prefetchQueue.clear();
    for (const QString &s : std::as_const(styles)) {
        for (int z = 13; z <= 17; ++z) {
            const int radius = (z == 13) ? 1 : ((z == 15 || z == 16) ? 3 : 2);
            int cx = 0;
            int cy = 0;
            lonLatToTile(lat, lon, z, cx, cy);
            const int maxIndex = (1 << z) - 1;
            for (int dx = -radius; dx <= radius; ++dx) {
                for (int dy = -radius; dy <= radius; ++dy) {
                    const int tx = cx + dx;
                    const int ty = cy + dy;
                    if (tx < 0 || ty < 0 || tx > maxIndex || ty > maxIndex)
                        continue;
                    if (QFileInfo::exists(diskPath(s, z, tx, ty)))
                        continue;
                    m_prefetchQueue.enqueue({ s, z, tx, ty });
                }
            }
        }
    }

    if (m_prefetchQueue.isEmpty()) {
        // Vùng này đã có đủ trong bộ nhớ offline — không làm gì (tránh tải lại ô gây nháy).
        return;
    }
    m_prefetching = true;
    m_prefetchActive = 0;
    m_prefetchTotal = int(m_prefetchQueue.size());
    m_prefetchDone = 0;
    emit prefetchChanged();
    pumpPrefetch();
}

void MapTileCache::pumpPrefetch()
{
    while (m_prefetchActive < kPrefetchParallel && !m_prefetchQueue.isEmpty()) {
        const TileId tile = m_prefetchQueue.dequeue();
        ++m_prefetchActive;
        download(urlsFor(tile.style, tile.z, tile.x, tile.y), 0, tile.style, tile.z, tile.x, tile.y,
                 [this](const QImage &, bool) {
            --m_prefetchActive;
            ++m_prefetchDone;
            emit prefetchChanged();
            if (m_prefetchQueue.isEmpty() && m_prefetchActive == 0)
                finishPrefetch();
            else
                pumpPrefetch();
        });
    }
}

void MapTileCache::finishPrefetch()
{
    m_prefetching = false;
    m_prefetchQueue.clear();
    emit prefetchChanged();
    const int remaining = scanAndPruneCache(m_root);
    if (remaining != m_cachedTiles) {
        m_cachedTiles = remaining;
        emit cacheStatsChanged();
    }
    refreshTiles();
}

// ───────────────────────────── MapTileProvider ─────────────────────────────

QQuickImageResponse *MapTileProvider::requestImageResponse(const QString &id, const QSize &)
{
    auto *response = new MapTileResponse;

    const QString clean = id.section(QLatin1Char('?'), 0, 0);
    const QStringList parts = clean.split(QLatin1Char('/'));
    bool okZ = false;
    bool okX = false;
    bool okY = false;
    const QString style = parts.value(0);
    const int z = parts.value(1).toInt(&okZ);
    const int x = parts.value(2).toInt(&okX);
    const int y = parts.value(3).toInt(&okY);

    if (parts.size() != 4 || !okZ || !okX || !okY || !MapTileCache::validStyle(style)
        || z < 0 || z > kMaxZoom || x < 0 || y < 0 || x >= (1 << z) || y >= (1 << z)) {
        MapTileResponse::deliver(response, transparentTile());
        return response;
    }

    MapTileCache *cache = MapTileCache::instance();
    const QString key = MapTileCache::tileKey(style, z, x, y);

    QImage image;
    if (cache->findRam(key, &image) || cache->loadDisk(style, z, x, y, &image)) {
        MapTileResponse::deliver(response, image);
        return response;
    }

    // Không có trong cache: chuyển sang luồng GUI để tải mạng.
    QPointer<MapTileResponse> weak(response);
    QMetaObject::invokeMethod(cache, [cache, weak, style, z, x, y]() {
        if (!weak) {
            return;
        }
        cache->fetchNetworkTile(weak, style, z, x, y);
    }, Qt::QueuedConnection);
    return response;
}
