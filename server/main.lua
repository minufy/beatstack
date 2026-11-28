local enet = require("enet")

local host

-- 접속한 모든 피어의 상태
local connections = {}

-- JOIN을 완료한 플레이어
local players = {}

-- 현재 매치
local match = nil
local next_match_id = 0


local function send(peer, message)
    peer:send(message, 0, "reliable")
end


local function get_opponent(peer)
    if not match then
        return nil
    end

    if match.players[1] == peer then
        return match.players[2]
    elseif match.players[2] == peer then
        return match.players[1]
    end

    return nil
end


local function start_match()
    if #players ~= 2 then
        return
    end

    next_match_id = next_match_id + 1

    -- 두 클라이언트에 같은 시드를 전달
    local seed = math.random(1, 2147483646)

    match = {
        id = next_match_id,
        players = {players[1], players[2]},
        ended = false,
        ready = {}
    }

    send(
        match.players[1],
        ("START|%d|%d|1"):format(match.id, seed)
    )

    send(
        match.players[2],
        ("START|%d|%d|2"):format(match.id, seed)
    )

    print("Match started:", match.id, "seed:", seed)
end


local function remove_from_players(peer)
    for i = #players, 1, -1 do
        if players[i] == peer then
            table.remove(players, i)
        end
    end
end


local function handle_message(peer, message)
    local state = connections[peer]

    if not state then
        return
    end

    -- 매치 참가 요청
    if message == "JOIN" then
        if state.joined then
            return
        end

        if #players >= 2 then
            send(peer, "FULL")
            return
        end

        state.joined = true
        table.insert(players, peer)

        send(peer, "JOINED|" .. #players)

        if #players == 1 then
            send(peer, "WAITING")
            print("Waiting for opponent")
        else
            start_match()
        end

        return
    end

    -- JOIN하지 않은 클라이언트의 게임 메시지는 무시
    if not state.joined then
        return
    end

    -- 상대에게 공격 전달
    local lines = tonumber(message:match("^ATTACK|(%d+)$"))

    if lines then
        if lines < 1 or lines > 4 or lines % 1 ~= 0 then
            return
        end

        local opponent = get_opponent(peer)

        if match and not match.ended and opponent then
            send(opponent, "GARBAGE|" .. lines)
        end

        return
    end

    -- 게임 오버
    if message == "GAME_OVER" then
        local opponent = get_opponent(peer)

        if match and not match.ended and opponent then
            match.ended = true

            send(peer, "RESULT|LOSE")
            send(opponent, "RESULT|WIN")

            print("Match ended:", match.id)
        end

        return
    end

    -- 양쪽이 재대전을 요청하면 새 매치 시작
    if message == "REMATCH" then
        if not match or not match.ended then
            return
        end

        if not get_opponent(peer) then
            return
        end

        match.ready[peer] = true
        send(peer, "REMATCH_WAITING")

        local p1 = match.players[1]
        local p2 = match.players[2]

        if match.ready[p1] and match.ready[p2] then
            start_match()
        end
    end
end


local function handle_disconnect(peer)
    local opponent = get_opponent(peer)

    if opponent then
        -- 상대가 나갔으므로 현재 매치를 종료
        match = nil
        players = {opponent}

        send(opponent, "OPPONENT_LEFT")
        send(opponent, "WAITING")

        print("Opponent disconnected")
    else
        remove_from_players(peer)
    end

    connections[peer] = nil
end


function love.load()
    math.randomseed(os.time())

    -- 22122번 포트에서 접속 대기
    host = assert(enet.host_create("*:22122", 16))

    print("Tetris server started on UDP port 22122")
end


function love.update(dt)
    local event = host:service(0)

    -- 현재 대기 중인 이벤트를 모두 처리
    while event do
        if event.type == "connect" then
            connections[event.peer] = {
                joined = false
            }

            print("Connected:", event.peer)

        elseif event.type == "receive" then
            print("Received:", event.data)
            handle_message(event.peer, event.data)

        elseif event.type == "disconnect" then
            print("Disconnected:", event.peer)
            handle_disconnect(event.peer)
        end

        event = host:service(0)
    end
end
