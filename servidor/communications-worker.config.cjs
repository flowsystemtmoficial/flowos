module.exports = { apps: [{
  name: 'communications-worker',script:'src/communications/worker.js',instances:1,
  exec_mode:'fork',node_args:'--max-old-space-size=128',max_memory_restart:'180M',
  restart_delay:5000,kill_timeout:30000,time:true,
  env:{ DB_POOL_MAX:'2' },
}] };
