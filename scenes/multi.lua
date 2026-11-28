Multi = {}

require("scenes.base.draw")(Multi)
require("scenes.base.physics")(Multi)
require("scenes.base.update")(Multi)

local offset_x = 100

function Multi:init()
    Level:init()
    self:reset()
end

function Multi:reset()
    self.objects = {}
    self.game_1 = Game.new(-offset_x, 0)
    self.game_2 = Game.new(offset_x, 0)
end

function Multi:update(dt)
    if CONSOLE and Input.refresh.pressed then
        Level:refresh()
        self:reset()
    end

    Camera:update(dt)
    self.game_1:update(dt, Input)
    -- self.game_2:update(dt, Input)
    self:update_objects(dt)
end

function Multi:draw()
    love.graphics.setColor(COLORS.bg)
    love.graphics.rectangle("fill", 0, 0, Res.w, Res.h)
    Color.reset()

    Shaders.shadow:start()
    Camera:start()

    self:draw_objects()
    self.game_1:draw()
    self.game_2:draw()

    Camera:stop()
    Shaders.shadow:stop()
end

return Multi
