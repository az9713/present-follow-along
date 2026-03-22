import Foundation
import Network

// MARK: - Notification Names

extension Notification.Name {
    static let remotePlay = Notification.Name("remotePlay")
    static let remoteStop = Notification.Name("remoteStop")
    static let remoteScroll = Notification.Name("remoteScroll")
}

// MARK: - RemoteServer

class RemoteServer {
    private var listener: NWListener?
    weak var state: PresentationState?

    func start(state: PresentationState) {
        self.state = state
        let listener = try? NWListener(using: .tcp, on: 9123)
        listener?.newConnectionHandler = { [weak self] connection in
            self?.handleConnection(connection)
        }
        listener?.stateUpdateHandler = { state in
            if state == .ready {
                print("Remote server listening on port 9123")
            }
        }
        listener?.start(queue: .main)
        self.listener = listener
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.readHTTP(connection)
            case .failed, .cancelled:
                connection.cancel()
            default:
                break
            }
        }
        connection.start(queue: .main)
    }

    private func readHTTP(_ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) {
            [weak self] data, _, _, _ in
            guard let data = data, let httpString = String(data: data, encoding: .utf8) else {
                connection.cancel()
                return
            }
            self?.handleHTTPRequest(httpString, connection: connection)
        }
    }

    private func handleHTTPRequest(_ request: String, connection: NWConnection) {
        let lines = request.split(separator: "\n").map(String.init)
        guard let firstLine = lines.first else {
            sendResponse(connection, statusCode: 400, body: "")
            return
        }

        let parts = firstLine.split(separator: " ")
        guard parts.count >= 2 else {
            sendResponse(connection, statusCode: 400, body: "")
            return
        }

        let method = String(parts[0])
        let path = String(parts[1])

        // Extract POST body (last non-empty line after headers)
        let bodyLine = lines.last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })

        if path == "/" {
            sendResponse(connection, statusCode: 200, body: htmlRemoteControl())
        } else if path == "/live" {
            sendResponse(connection, statusCode: 200, body: htmlLiveView())
        } else if path == "/state" && method == "GET" {
            let currentNotes =
                state?.currentSlide?.notes.replacingOccurrences(of: "\"", with: "\\\"") ?? ""
            let currentURL =
                state?.currentSlide?.url.replacingOccurrences(of: "\"", with: "\\\"") ?? ""
            let json = """
                {
                    "isPresenting": \(state?.isPresenting ?? false),
                    "currentIndex": \(state?.currentIndex ?? 0),
                    "slideCount": \(state?.slides.count ?? 0),
                    "notes": "\(currentNotes)",
                    "elapsedTime": \(state?.elapsedSeconds ?? 0),
                    "elapsedFormatted": "\(state?.elapsedFormatted ?? "0:00")",
                    "currentURL": "\(currentURL)"
                }
                """
            sendResponse(
                connection, statusCode: 200, body: json, contentType: "application/json")
        } else if path == "/play" && method == "POST" {
            NotificationCenter.default.post(name: .remotePlay, object: nil)
            sendResponse(connection, statusCode: 200, body: "{}")
        } else if path == "/stop" && method == "POST" {
            NotificationCenter.default.post(name: .remoteStop, object: nil)
            sendResponse(connection, statusCode: 200, body: "{}")
        } else if path == "/next" && method == "POST" {
            state?.goToNext()
            sendResponse(connection, statusCode: 200, body: "{}")
        } else if path == "/prev" && method == "POST" {
            state?.goToPrevious()
            sendResponse(connection, statusCode: 200, body: "{}")
        } else if path == "/scroll" && method == "POST" {
            if let bodyLine, let dy = Double(bodyLine.trimmingCharacters(in: .whitespaces)) {
                NotificationCenter.default.post(
                    name: .remoteScroll, object: nil, userInfo: ["dy": dy])
            }
            sendResponse(connection, statusCode: 200, body: "{}")
        } else {
            sendResponse(connection, statusCode: 404, body: "Not Found")
        }

        connection.cancel()
    }

    private func sendResponse(
        _ connection: NWConnection, statusCode: Int, body: String,
        contentType: String = "text/html; charset=utf-8"
    ) {
        let statusMessage =
            statusCode == 200 ? "OK" : statusCode == 404 ? "Not Found" : "Bad Request"
        let bodyData = body.data(using: .utf8) ?? Data()
        let response =
            "HTTP/1.1 \(statusCode) \(statusMessage)\r\nContent-Type: \(contentType)\r\nContent-Length: \(bodyData.count)\r\nAccess-Control-Allow-Origin: *\r\nConnection: close\r\n\r\n"
        var data = response.data(using: .utf8)!
        data.append(bodyData)
        connection.send(content: data, completion: .contentProcessed({ _ in }))
    }

    // MARK: - Remote Control HTML

    private func htmlRemoteControl() -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1, user-scalable=no">
            <title>Present Remote</title>
            <style>
                * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
                body { font-family: -apple-system, system-ui, sans-serif; background: #111; color: #fff; margin: 0; padding: 16px; }
                .container { max-width: 400px; margin: 0 auto; }
                h1 { font-size: 20px; text-align: center; margin: 8px 0 16px; }
                #state { text-align: center; font-size: 24px; font-weight: 600; margin: 12px 0; }
                #timer { text-align: center; font-size: 14px; color: #888; margin: 4px 0 12px; }
                #notes { background: #1a1a2e; border-radius: 8px; padding: 12px; margin: 12px 0; font-size: 14px; color: #ccc; min-height: 60px; white-space: pre-wrap; display: none; }
                .btn-row { display: flex; gap: 8px; margin: 8px 0; }
                button { flex: 1; padding: 18px 12px; font-size: 18px; font-weight: 600; cursor: pointer; background: #333; color: #fff; border: none; border-radius: 10px; }
                button:active { background: #555; transform: scale(0.97); }
                .btn-prev { background: #2a2a3e; }
                .btn-next { background: #3a3aff; }
                .btn-play { background: #2d8a4e; }
                .btn-stop { background: #8a2d2d; }
                .scroll-area { height: 180px; background: #1a1a1a; border-radius: 10px; margin: 16px 0; touch-action: none; position: relative; overflow: hidden; }
                .scroll-area::after { content: '↕ Drag to scroll page'; position: absolute; top: 50%; left: 50%; transform: translate(-50%,-50%); color: #444; font-size: 14px; pointer-events: none; }
                .scroll-track { width: 4px; height: 100%; background: #333; position: absolute; right: 12px; top: 0; border-radius: 2px; }
                #url { text-align: center; font-size: 11px; color: #555; margin: 8px 0; word-break: break-all; }
            </style>
        </head>
        <body>
            <div class="container">
                <h1>Present Remote</h1>
                <div id="state">Loading...</div>
                <div id="timer"></div>
                <div id="notes"></div>
                <div class="btn-row">
                    <button class="btn-prev" onclick="prev()">← Prev</button>
                    <button class="btn-next" onclick="next()">Next →</button>
                </div>
                <div class="btn-row">
                    <button class="btn-play" onclick="play()">▶ Play</button>
                    <button class="btn-stop" onclick="stop()">■ Stop</button>
                </div>
                <div class="scroll-area" id="scrollArea">
                    <div class="scroll-track"></div>
                </div>
                <div id="url"></div>
            </div>
            <script>
                let scrolling = false;
                let scrollStartY = 0;

                async function updateState() {
                    try {
                        const resp = await fetch('/state');
                        const data = await resp.json();
                        const stateDiv = document.getElementById('state');
                        const timerDiv = document.getElementById('timer');
                        const notesDiv = document.getElementById('notes');
                        const urlDiv = document.getElementById('url');
                        if (data.slideCount === 0) {
                            stateDiv.textContent = 'No slides';
                            timerDiv.textContent = '';
                        } else {
                            stateDiv.textContent = 'Slide ' + (data.currentIndex + 1) + ' of ' + data.slideCount;
                            if (data.isPresenting) {
                                timerDiv.textContent = '⏱ ' + data.elapsedFormatted;
                            } else {
                                timerDiv.textContent = 'Not presenting';
                            }
                        }
                        if (data.notes && data.notes.length > 0) {
                            notesDiv.style.display = 'block';
                            notesDiv.textContent = data.notes;
                        } else {
                            notesDiv.style.display = 'none';
                        }
                        urlDiv.textContent = data.currentURL || '';
                    } catch (e) {
                        document.getElementById('state').textContent = 'Disconnected';
                    }
                }

                setInterval(updateState, 500);
                updateState();

                async function play() { await fetch('/play', {method: 'POST'}); updateState(); }
                async function stop() { await fetch('/stop', {method: 'POST'}); updateState(); }
                async function next() { await fetch('/next', {method: 'POST'}); updateState(); }
                async function prev() { await fetch('/prev', {method: 'POST'}); updateState(); }

                const scrollArea = document.getElementById('scrollArea');
                scrollArea.addEventListener('touchstart', (e) => {
                    scrolling = true;
                    scrollStartY = e.touches[0].clientY;
                    e.preventDefault();
                });
                scrollArea.addEventListener('touchmove', async (e) => {
                    if (!scrolling) return;
                    const dy = e.touches[0].clientY - scrollStartY;
                    if (Math.abs(dy) > 3) {
                        await fetch('/scroll', {method: 'POST', body: String(-dy * 2)});
                        scrollStartY = e.touches[0].clientY;
                    }
                    e.preventDefault();
                });
                scrollArea.addEventListener('touchend', () => { scrolling = false; });
                // Mouse support for desktop testing
                scrollArea.addEventListener('mousedown', (e) => { scrolling = true; scrollStartY = e.clientY; });
                window.addEventListener('mousemove', async (e) => {
                    if (!scrolling) return;
                    const dy = e.clientY - scrollStartY;
                    if (Math.abs(dy) > 3) {
                        await fetch('/scroll', {method: 'POST', body: String(-dy * 2)});
                        scrollStartY = e.clientY;
                    }
                });
                window.addEventListener('mouseup', () => { scrolling = false; });
            </script>
        </body>
        </html>
        """
    }

    // MARK: - Live Audience View HTML

    private func htmlLiveView() -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <title>Present - Live</title>
            <style>
                * { margin: 0; padding: 0; }
                body { background: #000; overflow: hidden; width: 100vw; height: 100vh; }
                iframe { width: 100vw; height: 100vh; border: none; }
                #status { position: fixed; top: 8px; right: 8px; background: rgba(0,0,0,0.7); color: #fff; padding: 4px 10px; border-radius: 4px; font: 12px -apple-system, system-ui, sans-serif; z-index: 10; }
                #waiting { display: flex; align-items: center; justify-content: center; width: 100vw; height: 100vh; color: #666; font: 24px -apple-system, system-ui, sans-serif; }
            </style>
        </head>
        <body>
            <div id="status"></div>
            <div id="waiting">Waiting for presentation...</div>
            <iframe id="slide" style="display:none"></iframe>
            <script>
                let currentURL = '';
                const iframe = document.getElementById('slide');
                const waiting = document.getElementById('waiting');
                const status = document.getElementById('status');

                async function poll() {
                    try {
                        const resp = await fetch('/state');
                        const data = await resp.json();
                        if (data.isPresenting && data.currentURL && data.currentURL !== currentURL) {
                            currentURL = data.currentURL;
                            iframe.src = currentURL;
                            iframe.style.display = 'block';
                            waiting.style.display = 'none';
                        }
                        if (data.isPresenting) {
                            status.textContent = (data.currentIndex + 1) + '/' + data.slideCount;
                        } else {
                            status.textContent = '';
                            if (currentURL) {
                                waiting.style.display = 'flex';
                                waiting.textContent = 'Presentation paused';
                                iframe.style.display = 'none';
                                currentURL = '';
                            }
                        }
                    } catch (e) {
                        status.textContent = 'Reconnecting...';
                    }
                }

                setInterval(poll, 1000);
                poll();
            </script>
        </body>
        </html>
        """
    }
}
