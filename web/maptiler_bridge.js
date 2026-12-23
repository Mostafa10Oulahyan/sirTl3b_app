/**
 * SIR TL3B — MapTiler Cloud + MapLibre GL JS v4 Bridge for Flutter Web.
 *
 * Uses MapTiler Cloud's Streets v4 vector style URL provided at runtime from
 * Flutter's `Env.maptilerStyleUrl` (`env/maps.env` -> `MAPTILER_API_KEY`).
 * No API key is hardcoded here.
 */
(function () {
  const _maps = new Map();

  function buildMarkerElement(m, onSelect) {
    const el = document.createElement('div');
    if (m.isPin) {
      el.style.cssText =
        'width:22px;height:22px;border-radius:999px;background:#C6FF3D;' +
        'border:3px solid #0A0E0B;box-shadow:0 0 0 6px rgba(198,255,61,0.28),0 4px 12px rgba(0,0,0,0.45);' +
        'cursor:pointer;';
    } else {
      const bg = m.selected ? '#C6FF3D' : '#F5F7F3';
      const scale = m.selected ? 'scale(1.1)' : 'scale(1.0)';
      el.textContent = m.label || '';
      el.style.cssText =
        'padding:6px 10px;border-radius:999px;background:' +
        bg +
        ';color:#0A0E0B;font-family:system-ui,-apple-system,sans-serif;' +
        'font-size:12px;font-weight:700;line-height:1;white-space:nowrap;' +
        'box-shadow:0 3px 10px rgba(0,0,0,0.45);cursor:pointer;' +
        'transform:' +
        scale +
        ';transition:transform 150ms ease,background-color 150ms ease;' +
        'border:1px solid rgba(10,14,11,0.2);';
    }
    el.addEventListener('click', (ev) => {
      ev.stopPropagation();
      if (typeof onSelect === 'function' && m.id) {
        onSelect(String(m.id));
      }
    });
    return el;
  }

  function syncMarkers(entry, markers) {
    for (const mk of entry.markers) {
      try {
        mk.remove();
      } catch (_) {}
    }
    entry.markers = [];

    if (!Array.isArray(markers)) return;
    for (const m of markers) {
      if (typeof m.lng !== 'number' || typeof m.lat !== 'number') continue;
      const el = buildMarkerElement(m, entry.onSelect);
      const draggable = entry.pickMode === true && m.isPin === true;
      const marker = new window.maplibregl.Marker({
        element: el,
        anchor: 'center',
        draggable: draggable,
      })
        .setLngLat([m.lng, m.lat])
        .addTo(entry.map);
      if (draggable && typeof entry.onMapTap === 'function') {
        marker.on('dragend', () => {
          const pos = marker.getLngLat();
          entry.onMapTap(pos.lat, pos.lng);
        });
      }
      entry.markers.push(marker);
    }
  }

  window.sirtl3bMap = {
    create(containerId, configJson, onSelect, onStatus, onMapTap) {
      try {
        if (!window.maplibregl) {
          // Wait briefly if deferred MapLibre GL JS is still loading before failing.
          let tries = 0;
          const retry = setInterval(() => {
            tries += 1;
            if (window.maplibregl) {
              clearInterval(retry);
              window.sirtl3bMap.create(containerId, configJson, onSelect, onStatus, onMapTap);
            } else if (tries >= 25) {
              clearInterval(retry);
              if (typeof onStatus === 'function') {
                onStatus('error:MapLibre GL JS failed to load. Check internet connectivity.');
              }
            }
          }, 200);
          return true;
        }
        const cfg = JSON.parse(configJson || '{}');
        if (!cfg.styleUrl) {
          if (typeof onStatus === 'function') {
            onStatus('error:MAPTILER_API_KEY is missing in env/maps.env.');
          }
          return false;
        }

        const container = document.getElementById(containerId);
        if (!container) return false;

        if (_maps.has(containerId)) {
          window.sirtl3bMap.destroy(containerId);
        }

        const map = new window.maplibregl.Map({
          container: container,
          style: cfg.styleUrl,
          center: [cfg.lng ?? -7.5898, cfg.lat ?? 33.5731],
          zoom: cfg.zoom ?? 12.2,
          interactive: cfg.interactive !== false,
          attributionControl: true,
        });

        if (cfg.interactive !== false && cfg.showControls !== false) {
          map.addControl(
            new window.maplibregl.NavigationControl({ showCompass: false }),
            'bottom-right'
          );
        }

        const entry = {
          map,
          markers: [],
          userMarker: null,
          onSelect,
          onStatus,
          onMapTap,
          pickMode: cfg.pickMode === true,
          loaded: false,
        };
        _maps.set(containerId, entry);

        if (entry.pickMode && typeof onMapTap === 'function') {
          map.getCanvas().style.cursor = 'crosshair';
          map.on('click', (ev) => {
            if (ev && ev.lngLat) {
              onMapTap(ev.lngLat.lat, ev.lngLat.lng);
            }
          });
        }

        // Attach DOM markers immediately so pitch prices are interactive right away.
        syncMarkers(entry, cfg.markers || []);

        const markReady = () => {
          if (entry.loaded) return;
          entry.loaded = true;
          map.resize();
          if (typeof onStatus === 'function') onStatus('ready');
        };

        map.on('styledata', markReady);
        map.on('load', () => {
          markReady();
          map.resize();
        });

        map.on('error', (ev) => {
          const msg =
            (ev && ev.error && (ev.error.message || ev.error.status)) ||
            'MapTiler tile/style error';
          if (!entry.loaded && typeof onStatus === 'function') {
            onStatus('error:' + String(msg));
          }
        });

        // Ensure canvas resizes cleanly when Flutter layout settles.
        if (typeof ResizeObserver !== 'undefined') {
          const ro = new ResizeObserver(() => {
            try {
              map.resize();
            } catch (_) {}
          });
          ro.observe(container);
          entry.resizeObserver = ro;
        }

        return true;
      } catch (err) {
        if (typeof onStatus === 'function') {
          onStatus('error:' + String((err && err.message) || err));
        }
        return false;
      }
    },

    update(containerId, configJson) {
      const entry = _maps.get(containerId);
      if (!entry) return false;
      try {
        const cfg = JSON.parse(configJson || '{}');
        syncMarkers(entry, cfg.markers || []);
        if (
          cfg.recenter === true &&
          typeof cfg.lng === 'number' &&
          typeof cfg.lat === 'number'
        ) {
          entry.map.flyTo({
            center: [cfg.lng, cfg.lat],
            zoom: cfg.zoom ?? entry.map.getZoom(),
            duration: 450,
          });
        }
        return true;
      } catch (_) {
        return false;
      }
    },

    requestUserLocation(containerId, onLocation) {
      const entry = _maps.get(containerId);
      if (!entry || !navigator.geolocation) {
        if (typeof onLocation === 'function') {
          onLocation(JSON.stringify({ ok: false, error: 'Geolocation unavailable in browser.' }));
        }
        return;
      }

      navigator.geolocation.getCurrentPosition(
        (pos) => {
          const lat = pos.coords.latitude;
          const lng = pos.coords.longitude;
          if (entry.userMarker) {
            try {
              entry.userMarker.remove();
            } catch (_) {}
          }
          const dot = document.createElement('div');
          dot.style.cssText =
            'width:16px;height:16px;border-radius:999px;background:#38BDF8;' +
            'border:3px solid #0A0E0B;box-shadow:0 0 0 8px rgba(56,189,248,0.28);';
          entry.userMarker = new window.maplibregl.Marker({
            element: dot,
            anchor: 'center',
          })
            .setLngLat([lng, lat])
            .addTo(entry.map);

          entry.map.flyTo({ center: [lng, lat], zoom: 13.5, duration: 550 });
          if (typeof onLocation === 'function') {
            onLocation(JSON.stringify({ ok: true, lat, lng }));
          }
        },
        (err) => {
          if (typeof onLocation === 'function') {
            onLocation(
              JSON.stringify({
                ok: false,
                error: (err && err.message) || 'Location permission denied.',
              })
            );
          }
        },
        { enableHighAccuracy: true, timeout: 8000 }
      );
    },

    destroy(containerId) {
      const entry = _maps.get(containerId);
      if (!entry) return;
      try {
        if (entry.resizeObserver) entry.resizeObserver.disconnect();
        for (const mk of entry.markers) mk.remove();
        if (entry.userMarker) entry.userMarker.remove();
        entry.map.remove();
      } catch (_) {}
      _maps.delete(containerId);
    },
  };

  window.sirtl3bLocation = {
    getCurrentPosition() {
      return new Promise((resolve) => {
        if (!navigator.geolocation) {
          resolve(
            JSON.stringify({
              ok: false,
              error: 'Geolocation is not supported by this browser.',
            })
          );
          return;
        }
        navigator.geolocation.getCurrentPosition(
          (pos) => {
            resolve(
              JSON.stringify({
                ok: true,
                lat: pos.coords.latitude,
                lng: pos.coords.longitude,
              })
            );
          },
          (err) => {
            resolve(
              JSON.stringify({
                ok: false,
                error: (err && err.message) || 'Location permission denied.',
              })
            );
          },
          { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 }
        );
      });
    },
  };
})();
