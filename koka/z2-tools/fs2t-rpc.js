var fs2tStatus = rpc.declare({ object: 'zapret-manager', method: 'fs2t_status', expect: { } });
var fs2tStart = rpc.declare({ object: 'zapret-manager', method: 'fs2t_start', params: [], expect: { } });
var fs2tStop = rpc.declare({ object: 'zapret-manager', method: 'fs2t_stop', expect: { } });
var fs2tApply = rpc.declare({ object: 'zapret-manager', method: 'fs2t_apply', params: ['path'], expect: { } });
var fs2tClear = rpc.declare({ object: 'zapret-manager', method: 'fs2t_clear', expect: { } });
