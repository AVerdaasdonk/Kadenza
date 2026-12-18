// Keeps covers on disk. Apple lets them expire within the hour, although a cover that changes
// gets another address.
#pragma once

#include <QDateTime>
#include <QNetworkAccessManager>
#include <QNetworkDiskCache>
#include <QQmlEngine>
#include <QQmlNetworkAccessManagerFactory>
#include <QStandardPaths>

class CoverCache : public QNetworkDiskCache {
public:
    using QNetworkDiskCache::QNetworkDiskCache;

    // Qt never uses an expired answer, so store covers with a later date.
    QIODevice *prepare(const QNetworkCacheMetaData &original) override {
        QNetworkCacheMetaData metaData(original);
        metaData.setExpirationDate(QDateTime::currentDateTimeUtc().addDays(90));
        QNetworkCacheMetaData::RawHeaderList headers;
        for (const auto &header : original.rawHeaders()) {
            const QByteArray name = header.first.toLower();
            if (name != "cache-control" && name != "expires" && name != "age") {
                headers.append(header);
            }
        }
        metaData.setRawHeaders(headers);
        return QNetworkDiskCache::prepare(metaData);
    }
};

class CachingAccessManagerFactory : public QQmlNetworkAccessManagerFactory {
public:
    QNetworkAccessManager *create(QObject *parent) override {
        auto *manager = new QNetworkAccessManager(parent);
        auto *cache = new CoverCache(manager);
        cache->setCacheDirectory(QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/covers"));
        cache->setMaximumCacheSize(200 * 1024 * 1024);
        manager->setCache(cache);
        return manager;
    }
};

inline void cacheImages(QQmlEngine &engine) {
    static CachingAccessManagerFactory factory;
    engine.setNetworkAccessManagerFactory(&factory);
}
