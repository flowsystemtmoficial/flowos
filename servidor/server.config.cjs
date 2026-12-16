module.exports = { apps: [{
  name: 'server', script: 'src/server.js', instances: 1,
  exec_mode: 'fork', max_memory_restart: '400M',
  kill_timeout: 10000, time: true,
}] };
