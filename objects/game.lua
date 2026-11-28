Game = {}
Game.__index = Game

function Game.new(x, y, seed)
    local self = setmetatable({}, Game)
    require("scenes.base.update")(self)
    require("scenes.base.draw")(self)

    self.objects = {}

    self.x = x
    self.y = y
    self.cam_x = Res.w/2-BOARD_W/2*CELL_SIZE
    self.cam_y = Res.h/2-BOARD_H/4*CELL_SIZE-BOARD_H/2*CELL_SIZE

    self.spawn_x = 3
    self.spawn_y = BOARD_H/2-2

    self:reset_timers()
    self.direction = 0
    self.randomizer = Randomizer.new(seed)

    self.next_panel = self:add(Panel.new((BOARD_W+1)*CELL_SIZE, self.spawn_y*CELL_SIZE))
    self.hold_panel = self:add(Panel.new(-CELL_SIZE*5, self.spawn_y*CELL_SIZE))
    self.board = self:add(Board.new())

    self.hold_type = nil
    self.holded = false
    self:spawn_mino()

    return self
end

function Game:draw()
    love.graphics.push()
    love.graphics.translate(-self.x+self.cam_x, -self.y+self.cam_y)
    self:draw_objects()
    love.graphics.pop()
end

function Game:update(dt, input)
    if input.right.pressed then
        self:set_direction(1)
    end
    if input.left.pressed then
        self:set_direction(-1)
    end
    if input.right.released and self.direction == 1  then
        if input.left.down then
            self:set_direction(-1)
        end
    end
    if input.left.released and self.direction == -1 then
        if input.right.down then
            self:set_direction(1)
        end
    end
    if input.right.up and input.left.up then
        self:set_direction(0)
    end

    if input.rotate_cw.pressed then
        self:rotate(1)
    end
    if input.rotate_ccw.pressed then
        self:rotate(-1)
    end
    if input.rotate_180.pressed then
        self:rotate(2)
    end
    if input.hard_drop.pressed then
        self:hard_drop()
    end
    if input.soft_drop.down then
        self:update_sdarr(dt)
    end
    if input.hold.pressed then
        self:hold()
    end

    if self.direction ~= 0 then
        self.das_timer = self.das_timer+dt
        if self.das_timer >= SETTINGS.das then
            self:update_arr(input.soft_drop.down)
        end
    end
end

function Game:set_direction(dx)
    if self.direction == dx then
        return
    end
    self.direction = dx
    self:reset_x_timers()
    if dx ~= 0 then
        self:move(dx, 0)
    end
end

function Game:update_arr(soft_drop)
    if SETTINGS.arr == 0 then
        for _ = 1, BOARD_W do
            self:move(self.direction, 0)
            if soft_drop then
                self:update_sdarr(0)
            end
        end
        return
    end
    while self.das_timer >= SETTINGS.das + self.arr_time do
        self:move(self.direction, 0)
        self.arr_time = self.arr_time + SETTINGS.arr
    end
end

function Game:update_sdarr(dt)
    if SETTINGS.sdarr == 0 then
        for _ = 1, BOARD_H do
            self:move(0, 1)
        end
    else
        self.sdarr_timer = self.sdarr_timer+dt
        if self.sdarr_timer >= self.sdarr_time then
            self:move(0, 1)
            self.sdarr_time = self.sdarr_time+SETTINGS.sdarr
        end
    end
end

function Game:spawn_mino()
    local mino_type = self.randomizer:next()
    self.mino = self:add(Mino.new(self.spawn_x, self.spawn_y, mino_type, self.board))
    self.holded = false
    self.next_panel:update_contents(self.randomizer:peek(5))
    self.hold_panel:set_shadow(false)
end

function Game:move(dx, dy)
    local moved = self.mino:move(dx, dy)
    if moved then
        Audio.play("move")
    end
end

function Game:rotate(dr)
    self.mino:rotate(dr)
    Audio.play("rotate")
end

function Game:hard_drop()
    self.mino:hard_drop()
    self:spawn_mino()
    Audio.play("hard_drop")
end

function Game:hold()
    if self.holded then
       	return
    end
    local current_type = self.mino.type
    self.holded = true
    if self.hold_type == nil then
        self.mino:die()
        self:spawn_mino()
    else
        self.mino:die()
        self.mino = self:add(Mino.new(self.spawn_x, self.spawn_y, self.hold_type, self.board))
    end
    self.hold_type = current_type
    self.hold_panel:update_contents({self.hold_type})
    self.hold_panel:set_shadow(true)
end

function Game:reset_timers()
    self:reset_x_timers()
    self.sdarr_timer = 0
    self.sdarr_time = 0
end

function Game:reset_x_timers()
    self.das_timer = 0
    self.arr_timer = 0
    self.arr_time = 0
end

return Game
