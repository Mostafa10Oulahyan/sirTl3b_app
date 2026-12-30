/**
 * SIR TL3B — Google Maps Hybrid-Style MapLibre GL JS v4 Bridge for Flutter Web.
 *
 * - Defaults to crisp Google Maps Hybrid view (Esri Satellite Imagery + Roads +
 *   City/Neighborhood Place Labels) so web maps ALWAYS render vividly with zero
 *   black screens or API-key lockouts.
 * - Includes a floating Google Maps-style Satellite / Streets layer switcher
 *   (switching between Hybrid Satellite and MapTiler / Esri Streets).
 * - Preserves all pitch selection, drag-to-pin, zoom, and GPS location features.
 */
(function () {
  const _maps = new Map();

  function buildHybridSatelliteStyle() {
    return {
      version: 8,
      sources: {
        'esri-imagery': {
          type: 'raster',
          tiles: [
            'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
          ],
          tileSize: 256,
          attribution: 'Satellite · Esri',
        },
        'esri-roads': {
          type: 'raster',
          tiles: [
            'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
          ],
          tileSize: 256,
        },
        'esri-places': {
          type: 'raster',
          tiles: [
            'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
          ],
          tileSize: 256,
        },
      },
      layers: [
        { id: 'sat-base', type: 'raster', source: 'esri-imagery', minzoom: 0, maxzoom: 19 },
        { id: 'sat-roads', type: 'raster', source: 'esri-roads', minzoom: 0, maxzoom: 19 },
        { id: 'sat-places', type: 'raster', source: 'esri-places', minzoom: 0, maxzoom: 19 },
      ],
    };
  }

  function buildStreetRasterStyle() {
    return {
      version: 8,
      sources: {
        esri: {
          type: 'raster',
          tiles: [
            'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
          ],
          tileSize: 256,
          attribution: 'Streets · Esri · OpenStreetMap',
        },
      },
      layers: [
        { id: 'esri-streets', type: 'raster', source: 'esri', minzoom: 0, maxzoom: 19 },
      ],
    };
  }

  function buildMarkerElement(m, onSelect) {
    const wrap = document.createElement('div');
    wrap.style.cssText = 'cursor:pointer;display:flex;flex-direction:column;align-items:center;';

    if (m.isPin) {
      // Google Maps-style neon-lime teardrop location pin
      wrap.innerHTML =
        '<svg width="34" height="42" viewBox="0 0 34 42" fill="none" xmlns="http://www.w3.org/2000/svg" style="filter:drop-shadow(0 4px 8px rgba(0,0,0,0.55));">' +
        '<path d="M17 40C17 40 31 25.8 31 15.5C31 7.77 24.73 1.5 17 1.5C9.27 1.5 3 7.77 3 15.5C3 25.8 17 40 17 40Z" fill="#B8F36B" stroke="#0A0E0B" stroke-width="2.4"/>' +
        '<circle cx="17" cy="15.5" r="5.4" fill="#0A0E0B"/>' +
        '</svg>';
    } else {
      const bg = m.selected ? '#B8F36B' : '#101612';
      const fg = m.selected ? '#0A0E0B' : '#F5F7F3';
      const border = m.selected ? '#0A0E0B' : 'rgba(255,255,255,0.24)';
      const scale = m.selected ? 'scale(1.12)' : 'scale(1.0)';
      const shadow = m.selected
        ? '0 4px 14px rgba(184,243,107,0.45)'
        : '0 4px 10px rgba(0,0,0,0.55)';

      wrap.style.transform = scale;
      wrap.style.transition = 'transform 180ms cubic-bezier(0.22,1,0.36,1)';

      const pill = document.createElement('div');
      pill.textContent = m.label || '';
      pill.style.cssText =
        'padding:6px 11px;border-radius:999px;background:' +
        bg +
        ';color:' +
        fg +
        ';font-family:Inter,system-ui,-apple-system,sans-serif;' +
        'font-size:12px;font-weight:800;line-height:1;white-space:nowrap;' +
        'box-shadow:' +
        shadow +
        ';border:1.5px solid ' +
        border +
        ';';

      const tail = document.createElement('div');
      tail.style.cssText =
        'width:0;height:0;border-left:6px solid transparent;border-right:6px solid transparent;' +
        'border-top:6px solid ' +
        bg +
        ';margin-top:-1px;';

      wrap.appendChild(pill);
      wrap.appendChild(tail);
    }

    wrap.addEventListener('click', (ev) => {
      ev.stopPropagation();
      if (typeof onSelect === 'function' && m.id) {
        onSelect(String(m.id));
      }
    });
    return wrap;
  }

  function attachLayerToggle(container, entry) {
    if (entry.layerBtn) {
      try {
        entry.layerBtn.remove();
      } catch (_) {}
    }
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.setAttribute('aria-label', 'Switch map style');
    const syncStyle = () => {
      const hybrid = entry.mode === 'hybrid';
      btn.innerHTML =
        '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">' +
        '<polygon points="12 2 2 7 12 12 22 7 12 2"></polygon>' +
        '<polyline points="2 17 12 22 22 17"></polyline>' +
        '<polyline points="2 12 12 17 22 12"></polyline>' +
        '</svg><span>' +
        (hybrid ? 'Satellite' : 'Streets') +
        '</span>';
      btn.style.cssText =
        'position:absolute;top:10px;right:10px;z-index:10;height:36px;padding:0 12px;' +
        'display:inline-flex;align-items:center;gap:6px;border-radius:999px;cursor:pointer;' +
        'background:rgba(16,22,18,0.92);backdrop-filter:blur(8px);' +
        'color:' +
        (hybrid ? '#B8F36B' : '#F5F7F3') +
        ';border:1px solid ' +
        (hybrid ? 'rgba(184,243,107,0.55)' : 'rgba(255,255,255,0.18)') +
        ';font-family:Inter,system-ui,-apple-system,sans-serif;font-size:11.5px;font-weight:600;' +
        'box-shadow:0 4px 12px rgba(0,0,0,0.45);transition:all 180ms ease;';
    };
    syncStyle();
    btn.addEventListener('click', (ev) => {
      ev.stopPropagation();
      entry.mode = entry.mode === 'hybrid' ? 'street' : 'hybrid';
      syncStyle();
      const targetStyle =
        entry.mode === 'hybrid'
          ? buildHybridSatelliteStyle()
          : entry.streetStyleUrl && !entry.maptilerFailed
            ? entry.streetStyleUrl
            : buildStreetRasterStyle();
      try {
        entry.map.setStyle(targetStyle);
      } catch (_) {
        entry.map.setStyle(buildStreetRasterStyle());
      }
    });
    container.appendChild(btn);
    entry.layerBtn = btn;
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
        anchor: 'bottom',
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
        const container = document.getElementById(containerId);
        if (!container) return false;

        if (_maps.has(containerId)) {
          window.sirtl3bMap.destroy(containerId);
        }

        const map = new window.maplibregl.Map({
          container: container,
          style: buildHybridSatelliteStyle(),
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
          mode: 'hybrid',
          streetStyleUrl: cfg.styleUrl || '',
          maptilerFailed: false,
          layerBtn: null,
        };
        _maps.set(containerId, entry);

        attachLayerToggle(container, entry);

        if (entry.pickMode && typeof onMapTap === 'function') {
          map.getCanvas().style.cursor = 'crosshair';
          map.on('click', (ev) => {
            if (ev && ev.lngLat) {
              onMapTap(ev.lngLat.lat, ev.lngLat.lng);
            }
          });
        }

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
          if (entry.mode === 'street' && !entry.maptilerFailed) {
            entry.maptilerFailed = true;
            try {
              map.setStyle(buildStreetRasterStyle());
              return;
            } catch (_) {}
          }
          const msg =
            (ev && ev.error && (ev.error.message || ev.error.status)) ||
            'Map tile/style error';
          if (!entry.loaded && typeof onStatus === 'function') {
            onStatus('error:' + String(msg));
          }
        });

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
            'width:16px;height:16px;border-radius:999px;background:#2563EB;' +
            'border:3px solid #FFFFFF;box-shadow:0 0 0 8px rgba(56,189,248,0.28),0 2px 6px rgba(0,0,0,0.45);';
          entry.userMarker = new window.maplibregl.Marker({
            element: dot,
            anchor: 'center',
          })
            .setLngLat([lng, lat])
            .addTo(entry.map);

          entry.map.flyTo({ center: [lng, lat], zoom: 14.0, duration: 550 });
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
        { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 }
      );
    },

    destroy(containerId) {
      const entry = _maps.get(containerId);
      if (!entry) return;
      try {
        if (entry.layerBtn) entry.layerBtn.remove();
      } catch (_) {}
      try {
        if (entry.resizeObserver) entry.resizeObserver.disconnect();
      } catch (_) {}
      try {
        entry.map.remove();
      } catch (_) {}
      _maps.delete(containerId);
    },
  };
})();
