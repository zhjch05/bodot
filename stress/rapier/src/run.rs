pub fn run(file: &str, scene: &str) {
    use super::triple;
    let mut bodies = RigidBodySet::new();
    let mut shapes = ColliderSet::new();
    shapes.insert(ColliderBuilder::new(SharedShape::halfspace(Vector::Y)).friction(0.6f32.sqrt()));
    for line in scene.lines() {
        let dynamic = line.contains(" body ");
        let paddle = line.contains("body.mass=0");
        if !dynamic && !paddle && !line.contains(" collider") {
            continue;
        }
        let half = triple(line, "transform.scale=").map(|x| x * 0.5);
        let shape = if line.contains("shape=sphere") {
            ColliderBuilder::ball(half[0])
        } else {
            solid(half, line.contains("shape=cylinder"))
        };
        let body = if dynamic {
            RigidBodyBuilder::dynamic()
                .ccd_enabled(true)
                .angular_damping(0.05)
        } else if paddle {
            RigidBodyBuilder::kinematic_velocity_based().angvel(angle(triple(line, "body.turn=")))
        } else {
            RigidBodyBuilder::fixed()
        };
        let id = bodies.insert(
            body.translation(vector(triple(line, "transform.position=")))
                .rotation(angle(triple(line, "transform.rotation="))),
        );
        let shape = if dynamic {
            shape.mass(1.).friction(0.32f32.sqrt()).restitution(0.35)
        } else {
            shape.friction(0.5f32.sqrt())
        };
        shapes.insert_with_parent(
            shape
                .restitution_combine_rule(CoefficientCombineRule::Max)
                .friction_combine_rule(CoefficientCombineRule::Multiply),
            id,
            &mut bodies,
        );
    }
    let mut pipeline = PhysicsPipeline::new();
    let mut islands = IslandManager::new();
    let mut broad = BroadPhaseBvh::new();
    let mut narrow = NarrowPhase::new();
    let mut joints = ImpulseJointSet::new();
    let mut multi = MultibodyJointSet::new();
    let mut soft = SoftBodySet::new();
    let mut ccd = CCDSolver::new();
    let params = IntegrationParameters {
        dt: 1. / 120.,
        ..Default::default()
    };
    let mut samples = Vec::new();
    let mut awake = 0;
    let mut contacts = 0;
    let gravity = vector([0., -15., 0.]);
    for tick in 0..600 {
        let start = std::time::Instant::now();
        pipeline.step(
            gravity,
            &params,
            &mut islands,
            &mut broad,
            &mut narrow,
            &mut bodies,
            &mut shapes,
            &mut joints,
            &mut multi,
            &mut soft,
            &mut ccd,
            &(),
            &(),
        );
        let ns = start.elapsed().as_nanos();
        if tick >= 120 {
            samples.push(ns);
            awake += bodies
                .iter()
                .filter(|(_, b)| b.is_dynamic() && !b.is_sleeping())
                .count();
            contacts += narrow
                .contact_pairs()
                .filter(|p| p.has_any_active_contact())
                .count();
        }
    }
    samples.sort_unstable();
    println!(
        "{file},480,{},{},{},{},{},",
        samples[240],
        samples[455],
        samples.iter().sum::<u128>() / 480,
        awake / 480,
        contacts / 480
    );
}
