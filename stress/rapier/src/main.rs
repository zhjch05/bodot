// Reference for the generated Cascade scenes, not a general scene loader.
fn triple(line: &str, key: &str) -> [f32; 3] {
    let Some((_, value)) = line.split_once(key) else {
        return [0.; 3];
    };
    if let Some(rest) = value.strip_prefix('(') {
        let mut fields = rest.split(')').next().unwrap().split(", ");
        std::array::from_fn(|_| fields.next().unwrap().parse().unwrap())
    } else {
        [value.split_whitespace().next().unwrap().parse().unwrap(); 3]
    }
}
mod planar {
    use rapier2d::prelude::*;
    fn vector([x, y, _]: [f32; 3]) -> Vector {
        Vector::new(x, y)
    }
    fn angle([_, _, z]: [f32; 3]) -> f32 {
        z.to_radians()
    }
    fn solid([x, y, _]: [f32; 3], _: bool) -> ColliderBuilder {
        ColliderBuilder::cuboid(x, y)
    }
    include!("run.rs");
}
mod spatial {
    use rapier3d::prelude::*;
    fn vector([x, y, z]: [f32; 3]) -> Vector {
        Vector::new(x, y, z)
    }
    fn angle(v: [f32; 3]) -> Vector {
        vector(v.map(f32::to_radians))
    }
    fn solid([x, y, z]: [f32; 3], pin: bool) -> ColliderBuilder {
        if pin {
            ColliderBuilder::cylinder(y, x)
        } else {
            ColliderBuilder::cuboid(x, y, z)
        }
    }
    include!("run.rs");
}
fn main() {
    let file = std::env::args().nth(2).unwrap();
    let scene = std::fs::read_to_string(&file).unwrap();
    if scene.contains("rules.flat=true") {
        planar::run(&file, &scene)
    } else {
        spatial::run(&file, &scene)
    }
}
