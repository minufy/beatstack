local enet = require("enet")
local json = require("modules.json")

local host = enet.host_create("*:22122", 16)

local peers = {}
local players = {}
local match = nil
local next_match_id = 0

math.randomseed(os.time())

local function send(peer, data, reliable)
    peer:send(
        json.encode(data),
        0,
        reliable and "reliable" or "unreliable"
    )
end

local function opponent(peer)
    if not match then return nil end

    if match.players[1] == peer then
        return match.players[2]
    elseif match.players[2] == peer then
        return match.players[1]
    end
end

local function start_match()
    next_match_id = next_match_id+1

    match = {
        id = next_match_id,
        players = {players[1], players[2]},
        ended = false,
    }

    local seed = math.random(1, 2147483646)

    for slot, peer in ipairs(match.players) do
        send(peer, {
            type = "start",
            match_id = match.id,
            seed = seed,
            slot = slot,
        }, true)
    end
end

local function handle_message(peer, data)
    local state = peers[peer]
    if not state or type(data) ~= "table" then return end

    if data.type == "join" then
        if state.joined then return end

        if #players >= 2 then
            send(peer, {type = "full"}, true)
            return
        end

        state.joined = true
        players[#players+1] = peer

        if #players == 2 then
            start_match()
        else
            send(peer, {type = "waiting"}, true)
        end

        return
    end

    if not match or match.ended
        or not state.joined
        or data.match_id ~= match.id then
        return
    end

    local other = opponent(peer)
    if not other then return end

    if data.type == "state" then
        -- 최신 보드 상태 중계
        send(other, data, false)

    elseif data.type == "attack" then
        -- 공격 메시지는 반드시 전달
        send(other, {
            type = "attack",
            match_id = match.id,
            lines = data.lines,
        }, true)

    elseif data.type == "game_over" then
        match.ended = true

        send(peer, {
            type = "result",
            match_id = match.id,
            result = "lose",
        }, true)

        send(other, {
            type = "result",
            match_id = match.id,
            result = "win",
        }, true)

        -- 다음 게임을 받을 수 있도록 방 초기화
        for _, p in ipairs(match.players) do
            peers[p].joined = false
        end

        players = {}
        match = nil
    end
end

local function disconnect(peer)
    local other = opponent(peer)

    if other then
        send(other, {type = "opponent_left"}, true)

        match = nil
        players = {other}
    else
        for i = #players, 1, -1 do
            if players[i] == peer then
                table.remove(players, i)
            end
        end
    end

    peers[peer] = nil
end

function love.update()
    local event = host:service(0)

    while event do
        if event.type == "connect" then
            peers[event.peer] = {joined = false}

        elseif event.type == "receive" then
            local ok, data = pcall(json.decode, event.data)

            if ok then
                handle_message(event.peer, data)
            end

        elseif event.type == "disconnect" then
            disconnect(event.peer)
        end

        event = host:service(0)
    end
end
