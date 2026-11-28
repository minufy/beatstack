local enet = require("enet")
local json = require("modules.json")

local Net = {}
Net.__index = Net

function Net.new()
    local self = setmetatable({}, Net)
    self.host = assert(enet.host_create())
    self.peer = nil
    self.connected = false

    self.match_id = nil
    self.seq = 0
    self.next_state_time = 0

    self.remote_state = nil
    self.callbacks = {}
    return self
end

function Net:connect(address, port)
    self.peer = self.host:connect(("%s:%d"):format(address, port))
end

function Net:on(event, callback)
    self.callbacks[event] = callback
end

function Net:send(data, reliable)
    if not self.connected then
        return
    end

    self.peer:send(json.encode(data), 0, reliable and "reliable" or "unreliable")
end

function Net:handle(data)
    if data.type == "start" then
        self.match_id = data.match_id
        self.seq = 0
        self.next_state_time = love.timer.getTime()
        self.remote_state = nil
    elseif data.type == "state" then
        if data.match_id ~= self.match_id then
            return
        end
        if self.remote_state and data.seq <= self.remote_state.seq then
            return
        end
        self.remote_state = data
    elseif data.type == "result" or data.type == "opponent_left" then
        self.match_id = nil
        self.remote_state = nil
    end

    local callback = self.callbacks[data.type]

    if callback then
        callback(data)
    end
end

function Net:update(state)
    local event = self.host:service(0)

    while event do
        if event.type == "connect" then
            self.peer = event.peer
            self.connected = true

            self:send({
                type = "join",
            }, true)
        elseif event.type == "receive" then
            local ok, data = pcall(json.decode, event.data)

            if ok and type(data) == "table" then
                self:handle(data)
            end
        elseif event.type == "disconnect" then
            self.connected = false
            self.peer = nil
            self.match_id = nil
            self.remote_state = nil

            local callback = self.callbacks.disconnect
            if callback then callback() end
        end

        event = self.host:service(0)
    end

    -- 초당 20회 보드 상태 전송
    if self.connected and self.match_id and state then
        local now = love.timer.getTime()

        if now >= self.next_state_time then
            self.next_state_time = now+0.05
            self.seq = self.seq+1

            self:send({
                type = "state",
                match_id = self.match_id,
                seq = self.seq,

                board = state.board,
                active = state.active,
                score = state.score,
                alive = state.alive,
            }, false)
        end
    end
end

function Net:send_attack(lines)
    self:send({
        type = "attack",
        match_id = self.match_id,
        lines = lines,
    }, true)
end

function Net:game_over()
    self:send({
        type = "game_over",
        match_id = self.match_id,
    }, true)
end

return Net
