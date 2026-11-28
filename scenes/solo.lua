Solo = {}

require("scenes.base.draw")(Solo)
require("scenes.base.physics")(Solo)
require("scenes.base.update")(Solo)

function Solo:init()
    Level:init()
    self:reset()
end

function Solo:reset()
    self.objects = {}
    self.game = Game.new(0, 0)
end

function Solo:update(dt)
    if CONSOLE and Input.refresh.pressed then
        Level:refresh()
        self:reset()
    end

    Camera:update(dt)
    self.game:update(dt, Input)
    self:update_objects(dt)

    if Input.restart.pressed then
        SM:set_fade(function ()
            self:reset()
        end)
    end
end

function Solo:draw()
    love.graphics.setColor(COLORS.bg)
    love.graphics.rectangle("fill", 0, 0, Res.w, Res.h)
    Color.reset()

    Shaders.shadow:start()
    Camera:start()

    self:draw_objects()
    self.game:draw()

    Camera:stop()
    Shaders.shadow:stop()
end

return Solo
