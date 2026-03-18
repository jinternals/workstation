const http = require('http');
const os = require('os');

const PORT = 8080;

const server = http.createServer((req, res) => {
  const info = {
    message: '🚀 Hello from the Local Registry!',
    hostname: os.hostname(),
    platform: os.platform(),
    uptime: `${Math.floor(os.uptime())}s`,
    timestamp: new Date().toISOString(),
  };

  if (req.url === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ status: 'healthy' }));
    return;
  }

  res.writeHead(200, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(info, null, 2));
});

server.listen(PORT, () => {
  console.log(`Sample app listening on port ${PORT}`);
});
